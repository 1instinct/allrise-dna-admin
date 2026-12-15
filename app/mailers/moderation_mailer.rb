# Notifies the moderation inbox (Profiles.config.moderation_email, from ENV['MODERATION_EMAIL'])
# about new content reports. Carries the report snapshot (the profile's, or the review's) and the
# reporter's handle, never emails.
class ModerationMailer < ApplicationMailer
  def new_report(report)
    @report = report
    @snapshot = report.snapshot || {}
    @reporter_handle = report.reporter&.profile&.handle
    @admin_path = "#{Spree.admin_path.chomp('/')}/content_reports/#{report.id}"
    from = Spree::Store.default&.mail_from_address.presence
    message = mail(**{ to: Profiles.config.moderation_email, subject: subject_for(report), from: from }.compact)
    # This mail only, whatever the app's global setting: the caller logs a failed delivery.
    message.raise_delivery_errors = true
    message
  end

  private

  def subject_for(report)
    if report.review?
      "New report ##{report.id}: review of #{@snapshot['product']} rated #{@snapshot['rating']}/5 (#{report.reason})"
    else
      "New report ##{report.id}: profile @#{@snapshot['handle']} (#{report.reason})"
    end
  end
end
