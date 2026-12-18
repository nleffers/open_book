# Staging runs exactly like production. It's a separate Rails environment so it gets its own
# credentials (config/credentials/staging.yml.enc and staging.key) and never shares a secret with
# production (#8). Settings that should differ from production go below the require.
require_relative "production"
