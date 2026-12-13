module Visitors
  # The admin app's visitors (companion gem 0.7, /api/admin_native/v1/visitors) over this app's
  # sessions: plain hashes, registered as SpreeAdminNative.config.visitors_adapter in
  # config/initializers/chat.rb.
  #
  # A session argument may be what #session returned (a hash with an id), a VisitorSession or an
  # id; an unknown one raises ActiveRecord::RecordNotFound.
  class Adapter < SpreeAdminNative::Visitors::Adapter
    PER_PAGE = 25
    PER_PAGE_MAX = 100

    def available?
      VisitorSession.table_exists? && VisitorPageView.table_exists?
    rescue ActiveRecord::ActiveRecordError
      false
    end

    # filters: online (true: seen in the last 2 minutes; false: not; unset: all), surface (web, site or
    # app; web includes sessions from before surfaces; anything else is all), signed_in (true: only
    # sessions with a Spree user), page, per_page.
    # Returns { records: [session], total: } most recently seen first.
    def sessions(filters = {})
      filters = normalize(filters)
      scope = VisitorSession.includes({ contact: :user }, :user, order: :line_items)
      case boolean(filters[:online])
      when true then scope = scope.online
      when false then scope = scope.offline
      end
      scope = by_surface(scope, filters[:surface])
      scope = scope.where.not(user_id: nil) if boolean(filters[:signed_in])
      per_page = (filters[:per_page].presence || PER_PAGE).to_i.clamp(1, PER_PAGE_MAX)
      page = [filters[:page].to_i, 1].max
      total = scope.count
      records = scope.recent_first.offset((page - 1) * per_page).limit(per_page).to_a
      { records: present_all(records), total: total }
    end

    # The session hash plus pages: [{ url, title, at }] (newest first, the last 50), or nil.
    def session(id)
      record = VisitorSession.includes({ contact: :user }, :user, order: :line_items).find_by(id: id_of(id))
      return unless record

      present_all([record]).first.merge(
        pages: record.pages.limit(Visitors.config.page_view_limit).map do |view|
          { url: view.url, title: view.title, at: Chat::Presenter.time(view.created_at) }
        end
      )
    end

    # The visitor's open conversation, or a new one assigned to the staff member who started it.
    # Returns { conversation_id }.
    def start_conversation(session, admin)
      record = find!(session)
      conversation, created = Chat::Conversations.find_or_create(record.contact, channel: 'web', visitor_session: record)
      if created
        conversation.update!(assignee: admin) if admin && Chat::Conversations.admin?(admin)
      elsif conversation.visitor_session_id != record.id
        conversation.update!(visitor_session: record)
      end
      { conversation_id: conversation.id.to_s }
    end

    private

    # present for a page of sessions, with the conversations, experiments, pledges and other
    # surfaces looked up once for the page.
    def present_all(records)
      conversations = conversation_ids(records.map(&:contact_id))
      extras = {
        experiments: Visitors::Experiments.variants_for(records),
        pledges: Visitors::Pledges.for(records.map(&:order).compact),
        pledge_carts: Visitors::Pledges.pledge_carts(records.map(&:cart).compact),
        also_on: other_surfaces(records)
      }
      records.map { |record| present(record, conversations[record.contact_id], **extras) }
    end

    def present(record, conversation_id, experiments: {}, pledges: {}, pledge_carts: {}, also_on: {})
      contact = record.contact
      user = record.user || contact&.user
      cart = Chat::Presenter.cart(record.cart)
      cart = cart.merge(pledge_cart: true) if cart && pledge_carts[record.cart.id]
      utm = { source: record.utm_source, medium: record.utm_medium, campaign: record.utm_campaign }
      {
        id: record.id.to_s,
        contact: contact && { id: contact.id.to_s, name: contact.display_name, email: contact.email.presence },
        user_id: contact&.user_id&.to_s,
        current_url: record.current_url,
        current_title: record.current_title,
        referrer: record.referrer,
        utm: utm.values.any?(&:present?) ? utm : nil,
        device: record.device || 'desktop',
        country: record.country,
        started_at: Chat::Presenter.time(record.started_at),
        last_seen_at: Chat::Presenter.time(record.last_seen_at),
        online: record.online?,
        page_views: record.page_views.to_i,
        cart: cart,
        conversation_id: conversation_id&.to_s,
        surface: record.surface.presence || 'web',
        visitor_id: contact&.visitor_token&.first(8),
        platform: record.platform,
        app_version: record.app_version,
        user: user && { id: user.id.to_s, email: user.email, name: user_name(user) },
        also_on: also_on[record.id] || [],
        experiments: experiments[record.id] || [],
        pledge: pledges[record.order_id]
      }
    end

    # { session id => [surfaces] }: the other surfaces the session's user is online on right now.
    def other_surfaces(records)
      user_ids = records.map { |r| r.user_id || r.contact&.user_id }.compact.uniq
      return {} if user_ids.empty?

      online = VisitorSession.online.where(user_id: user_ids).pluck(:user_id, :surface)
      records.each_with_object({}) do |record, result|
        uid = record.user_id || record.contact&.user_id
        mine = record.surface.presence || 'web'
        others = online.select { |user_id, surface| user_id == uid && (surface.presence || 'web') != mine }.map { |_, s| s.presence || 'web' }.uniq
        result[record.id] = others if others.any?
      end
    end

    def by_surface(scope, surface)
      case surface.to_s
      when 'web' then scope.where(surface: [nil, 'web'])
      when 'site', 'app' then scope.where(surface: surface.to_s)
      else scope
      end
    end

    def user_name(user)
      user.try(:profile)&.name.presence || user.try(:full_name).presence
    end

    # Each contact's current (not closed) conversation id.
    def conversation_ids(contact_ids)
      return {} if contact_ids.empty?

      ThreadTable.conversations.not_closed.where(contact_id: contact_ids)
                 .order(Arel.sql('thread_tables.last_message_at ASC NULLS FIRST, thread_tables.id ASC'))
                 .pluck(:contact_id, :id).to_h
    end

    def normalize(filters)
      filters = filters.to_unsafe_h if filters.respond_to?(:to_unsafe_h)
      (filters || {}).to_h.symbolize_keys
    end

    def boolean(value)
      case value.to_s.downcase
      when 'true', '1', 'yes' then true
      when 'false', '0', 'no' then false
      end
    end

    def find!(session)
      return session if session.is_a?(VisitorSession)

      VisitorSession.find(id_of(session))
    end

    def id_of(session)
      case session
      when VisitorSession then session.id
      when Hash then session[:id] || session['id']
      else session
      end
    end
  end
end
