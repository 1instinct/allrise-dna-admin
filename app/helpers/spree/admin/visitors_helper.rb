module Spree
  module Admin
    # Small pieces of the Visitors pages: names, durations and ages from the adapter's ISO times.
    module VisitorsHelper
      def visitor_label(session)
        contact = session[:contact] || {}
        contact[:name].presence || contact[:email].presence || "Visitor ##{session[:id]}"
      end

      # "12 min" between two ISO times (or until now).
      def visitor_span(from_iso, to_iso = nil)
        from = parse_visitor_time(from_iso)
        return '' unless from

        to = parse_visitor_time(to_iso) || Time.current
        seconds = [(to - from).to_i, 0].max
        if seconds < 60 then "#{seconds} s"
        elsif seconds < 3600 then "#{seconds / 60} min"
        elsif seconds < 86_400 then "#{seconds / 3600} h #{(seconds % 3600) / 60} min"
        else "#{seconds / 86_400} d"
        end
      end

      def visitor_time(iso)
        time = parse_visitor_time(iso)
        time && l(time.in_time_zone, format: :short)
      end

      def visitor_utm(utm)
        return nil if utm.blank?

        utm.values_at(:source, :medium, :campaign).map(&:presence).compact.join(' / ')
      end

      SURFACE_LABELS = { 'web' => 'Web', 'site' => 'Site', 'app' => 'App' }.freeze
      PLATFORM_LABELS = { 'ios' => 'iOS', 'android' => 'Android' }.freeze

      # "Web", "Site" or "App · iOS 2.3.1" as a badge (the theme's own badge classes); session is the
      # adapter's hash or a carts row, anything without a surface reads as Web.
      def visitor_surface_badge(session)
        surface = SURFACE_LABELS.key?(session[:surface].to_s) ? session[:surface].to_s : 'web'
        label = SURFACE_LABELS[surface]
        if surface == 'app'
          detail = [PLATFORM_LABELS[session[:platform].to_s.downcase] || session[:platform].presence, session[:app_version].presence].compact.join(' ')
          label = "#{label} · #{detail}" if detail.present?
        end
        content_tag(:span, label, class: "badge #{surface == 'app' ? 'badge-info' : 'badge-light'} visitors__surface")
      end

      # The signed-in person, linked to their account; nil without one.
      def visitor_user_link(session)
        user = session[:user]
        return unless user

        link_to [user[:name].presence, user[:email]].compact.first, spree.edit_admin_user_path(user[:id]), class: 'font-weight-bold'
      end

      # The experiments column exists only where spree_experiments is installed.
      def visitors_experiments?
        defined?(Spree::Assignment) ? true : false
      end

      # "Pledged 25.00 USD · Campaign" for a pledge hash.
      def visitor_pledge_text(pledge)
        "#{pledge[:status].to_s.humanize.presence || 'Pledge'} #{pledge[:amount]} #{pledge[:currency]} · #{pledge[:campaign]}"
      end

      def visitor_online_dot(online)
        content_tag(:span, '', class: "visitors__dot#{' is-online' if online}", 'aria-hidden': 'true') +
          content_tag(:span, online ? 'Online' : 'Offline', class: 'sr-only')
      end

      private

      def parse_visitor_time(iso)
        iso.present? ? Time.zone.parse(iso.to_s) : nil
      rescue ArgumentError
        nil
      end
    end
  end
end
