module Spree
  module Api
    module V1
      # POST /api/v1/reports { target: { type: "profile", handle }, reason, details }. Bearer required.
      # POST /api/v1/reports { target: { type: "review", id }, reason, details }: a published review
      # the reporter can read (a wholesale one only by a wholesale account); open reports from three
      # different customers send it back to moderation (Reviews::Reports).
      #
      # 201 { id }; 404 unknown, hidden or blocked-either-way target; 422 { error, fields } for an
      # unknown type or reason, details > 500, reporting yourself or reporting a review twice;
      # 429 after 20 reports in 24 h.
      # Emails the moderation inbox (MODERATION_EMAIL) when one is configured, inline so a dyno
      # restart can't lose it. A mail failure never fails the report; it stays in the admin.
      class ReportsController < Spree::Api::BaseController
        include Profiles::ApiResponses

        TARGET_TYPES = %w[profile review].freeze

        before_action :require_bearer_user

        def create
          target = params.require(:target)
          type = target.is_a?(ActionController::Parameters) ? target[:type].to_s : ''
          unless TARGET_TYPES.include?(type)
            return render_error('Unknown report target', :unprocessable_entity, fields: { target: ['type is not supported'] })
          end

          return create_review_report(target) if type == 'review'

          profile = visible_profile(target[:handle], viewer: current_api_user)
          return render_not_found unless profile
          if profile.user_id == current_api_user.id
            return render_error("You can't report yourself", :unprocessable_entity, fields: { target: ["can't be yourself"] })
          end

          report = Spree::ContentReport.for_profile(profile, reporter: current_api_user, reason: params[:reason],
                                                             details: params[:details])
          return render_record_errors(report, 'Report could not be sent') unless report.valid?
          # Counted with the shared atomic counter, so parallel requests can't pass the limit.
          unless Profiles::RateLimit.allow?(current_api_user, :report)
            return render_error('Too many reports. Try again later.', :too_many_requests)
          end

          if report.save
            notify(report)
            render json: { id: report.id }, status: :created
          else
            render_record_errors(report, 'Report could not be sent')
          end
        end

        private

        def create_review_report(target)
          review = Spree::Review.published.find_by(id: target[:id])
          return render_not_found unless review && Reviews::Channel.visible_to?(review, current_api_user)
          if review.user_id.present? && review.user_id == current_api_user.id
            return render_error("You can't report your own review", :unprocessable_entity, fields: { target: ["can't be yours"] })
          end
          if Spree::ContentReport.about_review(review).where(status: 'open', reporter_id: current_api_user.id).exists?
            return render_error("You've already reported this review", :unprocessable_entity,
                                fields: { target: ['already reported'] })
          end

          report = Spree::ContentReport.for_review(review, reporter: current_api_user, reason: params[:reason],
                                                           details: params[:details])
          return render_record_errors(report, 'Report could not be sent') unless report.valid?
          unless Profiles::RateLimit.allow?(current_api_user, :report)
            return render_error('Too many reports. Try again later.', :too_many_requests)
          end

          report.save!
          Reviews::Reports.after_report(review)
          notify(report)
          render json: { id: report.id }, status: :created
        end

        def notify(report)
          return Rails.logger.warn('[profiles] MODERATION_EMAIL is not set; report not emailed') unless Profiles.config.moderation_email

          ModerationMailer.new_report(report).deliver_now
        rescue StandardError => e
          Rails.logger.error("[profiles] report #{report.id} email failed: #{e.class}")
        end
      end
    end
  end
end
