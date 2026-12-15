module Reviews
  # Loyalty points for a published product review: points_per_review, plus points_photo_bonus when
  # it has photos (settings). Paid once per buyer and product, the first time a review of it is
  # published, to a signed-in reviewer, whatever the rating (FTC 16 CFR 465.4: an incentive may
  # not depend on sentiment). Store reviews earn nothing.
  #
  # Each payment leaves a Spree::ReviewPointAward for the buyer and product, which outlives the
  # review: deleting a review and writing it again doesn't pay twice. A review that earns points
  # is flagged incentivized (set when submitted while points are offered, and again when paid), so
  # the page and Google's feed can say so.
  module AwardPoints
    module_function

    def call(review, settings: Spree::ReviewSetting.current, now: Time.current)
      return unless eligible?(review, settings)

      review.with_lock do
        next if review.points_awarded_at.present?

        points = points_for(review, settings)
        next unless claim_award(review, points, now)

        Spree::LoyaltyPointsCreditTransaction.create!(
          user: review.user, source: review, loyalty_points: points,
          comment: "Review of #{review.reviewable.try(:name)}".truncate(255)
        )
        review.update_columns(points_awarded_at: now, incentivized: true, updated_at: now)
        points
      end
    end

    # Inserts the buyer+product award row; false when one already exists (paid before, or by a
    # parallel request). ON CONFLICT keeps the surrounding transaction usable.
    def claim_award(review, points, now)
      inserted = Spree::ReviewPointAward.insert(
        { user_id: review.user_id, product_id: review.reviewable_id, review_id: review.id, points: points, awarded_at: now,
          created_at: now, updated_at: now },
        unique_by: :index_spree_review_point_awards_unique, returning: %w[id]
      )
      inserted.rows.any?
    end

    def eligible?(review, settings)
      review.published? && review.points_awarded_at.nil? && review.user.present? && !review.user.deleted? &&
        review.reviewable_type == Spree::Product.name && settings.points_per_review.positive? &&
        !awarded?(review.user, review.reviewable)
    end

    def points_for(review, settings)
      settings.points_per_review + (review.photos.attached? ? settings.points_photo_bonus : 0)
    end

    # Whether submitting this review now would earn points; recorded as Review#incentivized.
    def offered?(user, reviewable, settings: Spree::ReviewSetting.current)
      user.present? && reviewable.is_a?(Spree::Product) && settings.points_per_review.positive?
    end

    # Whether this buyer was already paid for reviewing this product (by this review or an earlier,
    # deleted one).
    def awarded?(user, reviewable)
      user.present? && reviewable.is_a?(Spree::Product) &&
        Spree::ReviewPointAward.exists?(user_id: user.id, product_id: reviewable.id)
    end
  end
end
