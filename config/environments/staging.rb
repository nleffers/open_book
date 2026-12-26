# Staging runs exactly like production. It's a separate Rails environment so it gets its own
# credentials (config/credentials/staging.yml.enc and staging.key) and never shares a secret with
# production (#8). Settings that should differ from production go below the require.
require_relative "production"

Rails.application.configure do
  # Links in staging's emails point at staging.
  config.action_mailer.default_url_options = { host: "staging-open-book.nleffers.dev", protocol: "https" }

  # Staging can't email real people: only addresses under mail_allowlist in its credentials (#12).
  config.action_mailer.interceptors = %w[ AllowlistInterceptor ]

  config.solid_errors.email_subject_prefix = "[Open Book staging]"
end
