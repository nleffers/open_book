require "active_support/core_ext/integer/time"

Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Code is not reloaded between requests.
  config.enable_reloading = false

  # Eager load code on boot for better performance and memory savings (ignored by Rake tasks).
  config.eager_load = true

  # Full error reports are disabled.
  config.consider_all_requests_local = false

  # Turn on fragment caching in view templates.
  config.action_controller.perform_caching = true

  # Cache assets for far-future expiry since they are all digest stamped.
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  # config.asset_host = "http://assets.example.com"

  # Store uploaded files on the local file system (see config/storage.yml for options).
  config.active_storage.service = :local

  # Assume all access to the app is happening through a SSL-terminating reverse proxy.
  config.assume_ssl = true

  # Force all access to the app over SSL, use Strict-Transport-Security, and use secure cookies.
  config.force_ssl = true

  # Skip http-to-https redirect for the default health check endpoint.
  # config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  # Log to STDOUT with the current request id as a default log tag.
  config.log_tags = [ :request_id ]
  config.logger   = ActiveSupport::TaggedLogging.logger(STDOUT)

  # Change to "debug" to log everything (including potentially personally-identifiable information!).
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  # Prevent health checks from clogging up the logs.
  config.silence_healthcheck_path = "/up"

  # Don't log any deprecations.
  config.active_support.report_deprecations = false

  # Replace the default in-process memory cache store with a durable alternative.
  config.cache_store = :solid_cache_store

  # Replace the default in-process and non-durable queuing backend for Active Job.
  config.active_job.queue_adapter = :solid_queue
  config.solid_queue.connects_to = { database: { writing: :queue } }

  # Set host to be used by links generated in mailer templates. staging.rb sets its own.
  config.action_mailer.default_url_options = { host: "open-book.nleffers.dev", protocol: "https" }

  # Send email through Resend (#12). The password is this environment's Resend API key. Port 465 is
  # encrypted from the first byte. Delivery errors are raised, Action Mailer's default, so an email
  # that can't be sent is tried again (EmailDeliveryJob).
  config.action_mailer.delivery_method = :smtp
  config.action_mailer.smtp_settings = {
    address: "smtp.resend.com",
    port: 465,
    tls: true,
    user_name: "resend",
    password: Rails.application.credentials.resend_api_key,
    authentication: :plain
  }

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation cannot be found).
  config.i18n.fallbacks = true

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false

  # Only use :id for inspections in production.
  config.active_record.attributes_for_inspect = [ :id ]

  # Enable DNS rebinding protection and other `Host` header attacks.
  # config.hosts = [
  #   "example.com",     # Allow requests from example.com
  #   /.*\.example\.com/ # Allow requests from subdomains like `www.example.com`
  # ]
  #
  # Skip DNS rebinding protection for the default health check endpoint.
  # config.host_authorization = { exclude: ->(request) { request.path == "/up" } }

  # Saves errors in their own database, and emails about one when it's new or comes back after it was marked as resolved (#85).
  # Without these credentials, nothing is emailed, and there's no page for them (routes.rb).
  config.solid_errors.connects_to = { database: { writing: :errors } }
  config.solid_errors.send_emails = true
  config.solid_errors.email_every_occurrence = false
  config.solid_errors.email_from = "Open Book <no-reply@open-book-mail.nleffers.dev>"
  config.solid_errors.email_to = Rails.application.credentials.dig(:solid_errors, :email_to)
  config.solid_errors.email_subject_prefix = "[Open Book]"
  config.solid_errors.username = Rails.application.credentials.dig(:solid_errors, :username)
  config.solid_errors.password = Rails.application.credentials.dig(:solid_errors, :password)
  # When Postgres refuses a row, the lines after the first quote all of it, such as someone's email address.
  config.solid_errors.recorded_message = ->(error:, **) { error.is_a?(ActiveRecord::StatementInvalid) ? error.message.lines.first.chomp : error.message }
end
