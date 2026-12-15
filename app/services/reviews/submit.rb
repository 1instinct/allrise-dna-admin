module Reviews
  # Creates or edits a customer's review, then sends it through moderation.
  #
  #   Reviews::Submit.call(reviewable: product, user: user, params: { rating: 5, body: '...' })
  #   Reviews::Submit.call(reviewable: product, review_request: request, params: {...}, source: 'email')
  #   Reviews::Submit.call(reviewable: store, user: user, params: {...})   # store review
  #
  # Who may review: product reviews need an eligible purchase (Reviews::Eligibility), from the
  # signed-in user's orders or from the email link's order. Store reviews need an order that
  # passes the same rule (completed, not canceled, something shipped).
  # Submitting again for the same product edits the existing review, which goes back through
  # moderation. An edit changes only the fields it sends: a field left out keeps its value, an
  # explicit blank clears the optional text. The channel set when the review was written (or by
  # an admin since) is kept. remove_photo_ids are the review's photo attachments to drop; they
  # are deleted with the save, so a refused edit keeps them, and the caller purges their blobs.
  # Raises Reviews::Error (:not_eligible, :forbidden); returns a Result whose review carries
  # validation errors when it couldn't be saved.
  class Submit
    PERMITTED = %i[rating title body display_name attribute_ratings photos locale].freeze
    Result = Struct.new(:review, :created, keyword_init: true) do
      def success?
        review.persisted? && review.errors.empty?
      end
    end

    def self.call(**args)
      new(**args).call
    end

    # Holds only a person clears: an edit keeps them (rejected and hidden reviews come back as manual).
    STAFF_HOLDS = %w[manual reported].freeze

    attr_reader :reviewable, :user, :review_request, :params, :source, :ip, :line_item_id, :remove_photo_ids, :settings

    def initialize(reviewable:, params:, user: nil, review_request: nil, source: nil, ip: nil, line_item_id: nil,
                   remove_photo_ids: nil, settings: Spree::ReviewSetting.current)
      @reviewable = reviewable
      @user = user
      @review_request = review_request
      @params = params.to_h.symbolize_keys.slice(*PERMITTED)
      @source = source || (review_request ? 'email' : 'web')
      @ip = ip
      @line_item_id = line_item_id
      @remove_photo_ids = Array(remove_photo_ids).map { |id| Integer(id.to_s, 10, exception: false) }.compact
      @settings = settings
    end

    def call
      raise Reviews::Error, :not_enabled unless settings.enabled
      raise Reviews::Error.new(:forbidden, 'Staff accounts cannot review') if user&.admin?

      order, line_item = purchase!
      review = find_existing(order) || Spree::Review.new(reviewable: reviewable)
      created = review.new_record?
      removed = review.photos_attachments.select { |attachment| remove_photo_ids.include?(attachment.id) }
      assign(review, order, line_item, removed)

      # Saved on its own first: photos upload when that save commits. Moderation runs after, so
      # its row lock (which reloads the record, dropping un-uploaded attachments) can't lose them.
      # Until moderation finishes the review is pending, so a failure there leaves it held.
      was_published = review.published?
      staff_hold = staff_hold(review)
      review.status = 'pending'
      review.moderation_reason = staff_hold || 'manual'
      return Result.new(review: review, created: created) unless save(review, removed)

      # An edit of a published review has just left the published set.
      Reviews::RefreshStats.call(reviewable) if was_published
      if staff_hold
        Reviews::Moderation.hold!(review, staff_hold)
      else
        Reviews::Moderation.apply_initial_status!(review, settings: settings)
      end
      Result.new(review: review, created: created)
    end

    private

    def product?
      reviewable.is_a?(Spree::Product)
    end

    # A review a person has to clear stays with them through a customer's edit, never straight to
    # the page: rejected or hidden by an admin (back as manual), or already held for a person
    # (manual) or by customer reports (reported). Other holds are re-checked on the new text.
    def staff_hold(review)
      return 'manual' if %w[rejected hidden].include?(review.status_was)

      review.moderation_reason_was if review.status_was == 'pending' && STAFF_HOLDS.include?(review.moderation_reason_was)
    end

    # Photos the customer removed are deleted in the same transaction as the save, so a refused
    # edit (too many photos, say) keeps them.
    def save(review, removed)
      return review.save if removed.empty?

      saved = Spree::Review.transaction do
        ActiveStorage::Attachment.where(id: removed.map(&:id)).delete_all
        review.photos_attachments.reset
        review.save || raise(ActiveRecord::Rollback)
      end
      saved == true
    end

    def store?
      reviewable.is_a?(Spree::Store)
    end

    # The order (and for products, line item) that proves the purchase.
    def purchase!
      order = review_request&.order
      if product?
        item = Reviews::Eligibility.item(product: reviewable, user: user, order: order, line_item_id: line_item_id)
        raise Reviews::Error.new(:not_eligible, "You can review this once it's shipped to you") unless item

        [item.order, item.line_item]
      elsif store?
        # The email link's order; otherwise an edit keeps the order the review was written for
        # while it still qualifies. Either way the order must pass the shipped-order rule.
        own_order = own_store_review&.order
        order ||= (own_order if Reviews::Eligibility.shipped_order?(own_order)) ||
                  Reviews::Eligibility.latest_shipped_order(user)
        unless Reviews::Eligibility.shipped_order?(order)
          raise Reviews::Error.new(:not_eligible, 'You can review us once an order has shipped')
        end

        [order, nil]
      else
        raise ArgumentError, "can't review a #{reviewable.class.name}"
      end
    end

    def own_store_review
      user && Spree::Review.where(reviewable: reviewable).find_by(user_id: user.id)
    end

    def find_existing(order)
      scope = Spree::Review.where(reviewable: reviewable)
      (user && scope.find_by(user_id: user.id)) || scope.find_by(order_id: order.id)
    end

    def assign(review, order, line_item, removed)
      buyer = user || order.user
      review.assign_attributes(rating_and_text(review))
      review.assign_attributes(
        attribute_ratings: attribute_ratings(review),
        display_name: params[:display_name].to_s.strip.presence || review.display_name ||
                      Spree::Review.default_display_name(order: order, user: buyer),
        locale: params[:locale].presence || review.locale,
        user: review.user || user || order.user,
        order: order,
        line_item: line_item,
        variant: line_item&.variant,
        review_request: review.review_request || review_request,
        source: review.source.presence && !review.new_record? ? review.source : source,
        # Set once: an edit keeps it, including an admin's Reviews::Moderation.change_channel!.
        channel: review.new_record? ? Reviews::Channel.for(order: order, user: buyer) : review.channel,
        verified_purchase: true,
        ip_hash: ip.present? ? Digest::SHA256.hexdigest("review-ip:#{ip}") : review.ip_hash
      )
      if review.new_record?
        # Also when this buyer was paid for an earlier, deleted review of the product.
        review.incentivized = Reviews::AwardPoints.offered?(review.user, reviewable, settings: settings) ||
                              Reviews::AwardPoints.awarded?(review.user, reviewable)
      end
      review.edited_at = Time.current unless review.new_record?
      stage_photos(review, removed)
    end

    # Only the fields sent change. The rating goes to the model as sent (a string trimmed), so
    # its integer validation refuses 4.9 instead of the column truncating it to 4.
    def rating_and_text(review)
      attrs = {}
      if params.key?(:rating) || review.new_record?
        rating = params[:rating]
        attrs[:rating] = rating.is_a?(String) ? rating.strip.presence : rating
      end
      %i[title body].each do |field|
        attrs[field] = params[field].to_s.strip.presence if params.key?(field)
      end
      attrs
    end

    # The photos after this request: those kept plus the new uploads, set as one change (what
    # has_many_attached assignment does with replace_on_assign_to_many). Validation then counts
    # the final set; Attached::Many#attach on a changed record would count the existing ones twice.
    def stage_photos(review, removed)
      added = Array(params[:photos]).compact_blank
      return if added.empty? && removed.empty?

      kept = review.photos_attachments.reject { |attachment| removed.include?(attachment) }.map(&:blob)
      review.attachment_changes['photos'] = ActiveStorage::Attached::Changes::CreateMany.new('photos', review, kept + added)
    end

    # Only the questions asked about this product (or the store) are kept; others are refused.
    def attribute_ratings(review)
      given = params[:attribute_ratings]
      return review.attribute_ratings || {} if given.nil?

      given = given.to_unsafe_h if given.respond_to?(:to_unsafe_h)
      allowed = (product? ? Spree::ReviewAttribute.for_product(reviewable) : Spree::ReviewAttribute.for_store).pluck(:key)
      given.to_h.each_with_object({}) do |(key, value), out|
        next if value.blank?

        raise Reviews::Error.new(:invalid, "Unknown review question #{key}") unless allowed.include?(key.to_s)

        out[key.to_s] = whole_number(value)
      end
    end

    # "3" (multipart) becomes 3; anything else is kept as sent, so the model refuses 2.8 rather
    # than storing it as 2.
    def whole_number(value)
      value.is_a?(String) && value.strip.match?(/\A\d+\z/) ? value.strip.to_i : value
    end
  end
end
