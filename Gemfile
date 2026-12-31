source "https://rubygems.org"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1.4", ">= 8.1.4.1"
# The modern asset pipeline for Rails [https://github.com/rails/propshaft]
gem "propshaft"
# Use postgresql as the database for Active Record
gem "pg", "~> 1.1"
# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"
# Use JavaScript with ESM import maps [https://github.com/rails/importmap-rails]
gem "importmap-rails"
# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails"
# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails"
# Use Tailwind CSS [https://github.com/rails/tailwindcss-rails]
gem "tailwindcss-rails"
# Reusable pieces of a page, each a Ruby class with its own template and specs [https://github.com/ViewComponent/view_component]
gem "view_component", "~> 4.25"

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
gem "bcrypt", "~> 3.1.7"

# Rejects passwords found in known data breaches, via the Pwned Passwords range API [https://github.com/philnash/pwned]
gem "pwned", "~> 2.4"

# The codes and the QR code for two-step sign-in [https://github.com/mdp/rotp] [https://github.com/whomwah/rqrcode]
gem "rotp", "~> 6.4"
gem "rqrcode", "~> 3.2"

# Reads zipped Scrivener projects [https://github.com/rubyzip/rubyzip]
gem "rubyzip", "~> 3.10", require: "zip"

# Pagination, such as Open Mic's list [https://github.com/kaminari/kaminari]
gem "kaminari", "~> 1.3"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[ windows jruby ]

# Use the database-backed adapters for Rails.cache, Active Job, and Action Cable
gem "solid_cache"
gem "solid_queue"
gem "solid_cable"

# Saves errors in the database, shows them on a page, and emails about new ones [https://github.com/fractaledmind/solid_errors]
gem "solid_errors", "~> 0.12.0"

# Uploads the daily backup to Cloudflare R2, which has the same API as Amazon S3 [https://github.com/aws/aws-sdk-ruby]
gem "aws-sdk-s3", "~> 1.0", require: false

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Deploy this application anywhere as a Docker container [https://kamal-deploy.org]
gem "kamal", require: false

# Add HTTP asset caching/compression and X-Sendfile acceleration to Puma [https://github.com/basecamp/thruster/]
gem "thruster", require: false

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"

  # Audits gems for known security defects (use config/bundler-audit.yml to ignore issues)
  gem "bundler-audit", require: false

  # Static analysis for security vulnerabilities [https://brakemanscanner.org/]
  gem "brakeman", require: false

  # Omakase Ruby styling [https://github.com/rails/rubocop-rails-omakase/]
  gem "rubocop-rails-omakase", require: false

  # RSpec instead of Minitest [https://github.com/rspec/rspec-rails]
  gem "rspec-rails", "~> 8.1"
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console"
end

group :test do
  # Use system testing [https://guides.rubyonrails.org/testing.html#system-testing]
  # From GitHub until a release has teamcapybara/capybara#2868: resetting Chrome 158+ fails in 3.40.0. Go back to the
  # released gem once one has it.
  gem "capybara", github: "teamcapybara/capybara", ref: "2171fc39b83c8711bd7d9db84785e729f4c5f466"
  gem "selenium-webdriver"

  # Checks pages for accessibility problems [https://github.com/dequelabs/axe-core-gems]
  gem "axe-core-rspec", "~> 4.14"

  # Stops specs from making real HTTP requests, and stubs the ones they expect [https://github.com/bblimke/webmock]
  gem "webmock", "~> 5.1"
end
