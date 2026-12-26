# Sends every email the app queues (ApplicationMailer). One that's refused is tried again, because Resend refuses them once the day's
# 100 are used, and doesn't keep them (#68). What it answers then isn't documented, so any refusal counts, and so does a connection
# that fails.
#
# Tries get further apart, from seconds to over a day, and stop after about 7 days. Each one builds the email again, so its links are new.
class EmailDeliveryJob < ActionMailer::MailDeliveryJob
  # Net::OpenTimeout, Net::ReadTimeout, refused connections and so on.
  CONNECTION_ERRORS = [ Timeout::Error, SocketError, SystemCallError, IOError, OpenSSL::SSL::SSLError ]

  # Reported each time, or nobody would hear about it for 7 days.
  retry_on Net::SMTPError, *CONNECTION_ERRORS, wait: :polynomially_longer, attempts: 20, report: true
end
