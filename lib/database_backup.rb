require "open3"

# Copies the main database to storage outside the server, once a day (config/recurring.yml, #30). Uploaded files aren't in it, because
# they're never in the database. Neither are the cache, queue, cable and errors databases.
#
# It's encrypted on the way out of Postgres, so it's never on the disk unencrypted. The server only has the key that encrypts. The one
# that decrypts is kept somewhere else (docs/backups.md).
class DatabaseBackup
  class Error < StandardError; end

  def self.create
    new.create
  end

  def create
    Tempfile.create("backup", binmode: true) do |file|
      dump_to file
      upload file
    end
  end

  private
    def dump_to(file)
      Tempfile.create("backup-errors") do |errors|
        statuses = Open3.pipeline([ postgres_settings, "pg_dump", "--format=custom", "--no-password" ],
          [ "age", "--recipient", settings.fetch(:public_key) ], out: file.path, err: errors.path)
        raise Error, "The database couldn't be copied: #{errors.read.strip}" unless statuses.all?(&:success?)
      end
    end

    # As environment variables, because anyone on the server could see a password in a command's arguments.
    # Anything the app doesn't set is left alone, so this always connects to the same database as the app.
    def postgres_settings
      database = ActiveRecord::Base.connection_db_config.configuration_hash
      { "PGHOST" => database[:host], "PGPORT" => database[:port]&.to_s, "PGUSER" => database[:username], "PGPASSWORD" => database[:password],
        "PGDATABASE" => database[:database] }.compact
    end

    # Named after when it was made, such as 2027-01-05T080000Z.dump.age. The storage deletes it after 30 days, not the app.
    def upload(file)
      storage.put_object(bucket: settings.fetch(:bucket), key: "#{Time.current.utc.strftime("%Y-%m-%dT%H%M%SZ")}.dump.age", body: file)
    end

    def storage
      require "aws-sdk-s3"
      # R2 doesn't have regions, or all of Amazon's newer checksums.
      Aws::S3::Client.new(**settings.slice(:endpoint, :access_key_id, :secret_access_key), region: "auto",
        request_checksum_calculation: "when_required", response_checksum_validation: "when_required")
    end

    def settings
      Rails.application.credentials.backups!
    end
end
