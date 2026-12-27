# Resend sends 100 emails a day, shared by everyone. This stops one person using them up, by limiting what emails any address that's
# typed in (decision record 0025).
module EmailLimit
  extend ActiveSupport::Concern

  PER_DAY = 20

  class_methods do
    # One count for every controller that uses this: by account for someone who's signed in, and by IP address for anyone else.
    def limit_emails(**options)
      rate_limit to: PER_DAY, within: 1.day, name: "daily", scope: "emails", by: -> { Current.user&.to_global_id || request.remote_ip }, **options
    end
  end
end
