require "rails_helper"
require "aws-sdk-s3"
require "fugit"

# Uses the real pg_dump, pg_restore and age.
RSpec.describe DatabaseBackup do
  let(:key_file) { Tempfile.new("key").tap { |file| file.write(`age-keygen 2>/dev/null`) && file.flush } }
  let(:settings) do
    { endpoint: "https://storage.example.com", bucket: "backups", access_key_id: "id", secret_access_key: "secret",
      public_key: `age-keygen -y #{key_file.path}`.strip }
  end
  let(:uploads) { [] }

  before do
    allow(Rails.application).to receive(:credentials).and_return(ActiveSupport::InheritableOptions.new(backups: settings))
    stub_request(:put, %r{\Ahttps://backups\.storage\.example\.com/}).to_return do |request|
      uploads << request
      { status: 200 }
    end
  end

  it "uploads a copy of the database that only the key can open, named after when it was made" do
    travel_to(Time.utc(2027, 1, 5, 8)) { described_class.create }
    expect(uploads.sole.uri.path).to eq("/2027-01-05T080000Z.dump.age")

    copy = uploads.sole.body
    expect(copy).to start_with("age-encryption.org")
    expect(copy).not_to include("PGDMP")
    dump, status = Open3.capture2("age", "--decrypt", "--identity", key_file.path, stdin_data: copy, binmode: true)
    expect(status).to be_success
    contents, status = Open3.capture2("pg_restore", "--list", stdin_data: dump, binmode: true)
    expect(status).to be_success
    expect(contents).to include("TABLE DATA public users", "TABLE DATA public chapters", "TABLE DATA public comments")
  end

  it "uploads nothing if the database can't be copied, and says why without the password" do
    database = ActiveRecord::Base.connection_db_config
    allow(database).to receive(:configuration_hash).and_return(database.configuration_hash.merge(database: "missing", password: "hunter2"))
    allow(ActiveRecord::Base).to receive(:connection_db_config).and_return(database)
    expect { described_class.create }.to raise_error(DatabaseBackup::Error) { |error|
      expect(error.message).to start_with("The database couldn't be copied: pg_dump:")
      expect(error.message).not_to include("hunter2")
    }
    expect(uploads).to be_empty
  end

  it "leaves the port to the environment if the app does" do
    database = ActiveRecord::Base.connection_db_config
    allow(database).to receive(:configuration_hash).and_return(database.configuration_hash.except(:port))
    allow(ActiveRecord::Base).to receive(:connection_db_config).and_return(database)
    expect(described_class.new.send(:postgres_settings)).not_to have_key("PGPORT")
  end

  it "uploads nothing if it can't be encrypted" do
    settings[:public_key] = "not a key"
    expect { described_class.create }.to raise_error(DatabaseBackup::Error, /age: error/)
    expect(uploads).to be_empty
  end

  it "uploads nothing if only encrypting it fails" do
    allow(Open3).to receive(:pipeline).and_return([ true, false ].map { |success| instance_double(Process::Status, success?: success) })
    expect { described_class.create }.to raise_error(DatabaseBackup::Error)
    expect(uploads).to be_empty
  end

  it "raises an error if there are no settings" do
    allow(Rails.application).to receive(:credentials).and_return(ActiveSupport::InheritableOptions.new)
    expect { described_class.create }.to raise_error(KeyError)
  end

  it "raises an error if the storage refuses it" do
    stub_request(:put, %r{\Ahttps://backups\.storage\.example\.com/}).to_return(status: 403)
    expect { described_class.create }.to raise_error(Aws::S3::Errors::ServiceError)
  end

  it "runs every day on both servers" do
    schedule = Rails.application.config_for(:recurring, env: "production")
    expect(schedule).to eq(Rails.application.config_for(:recurring, env: "staging"))
    expect(Fugit.parse(schedule.dig(:back_up_database, :schedule)).rough_frequency).to eq(1.day)
  end
end
