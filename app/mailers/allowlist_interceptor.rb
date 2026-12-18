# Drops any email with a recipient who isn't under mail_allowlist in the environment's credentials.
# Registered only in staging.rb. With no list, nothing is sent.
class AllowlistInterceptor
  def self.delivering_email(message)
    allowed = Array(Rails.application.credentials.mail_allowlist).map { |address| address.strip.downcase }
    recipients = message.destinations.map(&:downcase)
    return if (recipients - allowed).empty?

    message.perform_deliveries = false
    # Action Mailer only logs a skipped email at the debug level, which staging doesn't show.
    Rails.logger.info "Email not sent: a recipient isn't on mail_allowlist (subject: #{message.subject})"
  end
end
