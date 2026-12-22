require "rails_helper"

RSpec.describe User, type: :model do
  let(:password) { "correct horse battery staple" }

  def build_user(**attributes)
    User.new({ name: "Reader", email_address: "reader@example.com", password: password, adult_confirmation: "1" }.merge(attributes))
  end

  it "is valid with a name, an email address, a long enough password and the 18+ confirmation" do
    expect(build_user).to be_valid
  end

  describe "name and pen name" do
    it "needs a name, but not a pen name" do
      expect(build_user(name: "  ")).not_to be_valid
      expect(build_user(pen_name: nil)).to be_valid
    end

    it "are stored stripped, and a blank pen name as none" do
      user = build_user(name: " Ada ", pen_name: "  ")
      expect([ user.name, user.pen_name ]).to eq([ "Ada", nil ])
    end

    it "uses the name as the pen name when there isn't one" do
      expect(build_user(name: "Ada").pen_name_or_name).to eq("Ada")
      expect(build_user(name: "Ada", pen_name: "A. Keeper").pen_name_or_name).to eq("A. Keeper")
    end
  end

  describe "email address" do
    it "is stored stripped and in lowercase" do
      expect(build_user(email_address: "  Reader@Example.COM ").email_address).to eq("reader@example.com")
    end

    it "must look like an email address" do
      user = build_user(email_address: "not an email")
      expect(user).not_to be_valid
      expect(user.errors[:email_address]).to include("is invalid")
    end

    it "can't belong to another account, whatever its case" do
      build_user.save!
      expect(build_user(email_address: "READER@example.com")).not_to be_valid
    end
  end

  describe "password" do
    it "needs at least 15 characters" do
      expect(build_user(password: "a" * 14)).not_to be_valid
      expect(build_user(password: "a" * 15)).to be_valid
    end

    it "counts characters, not bytes" do
      expect(build_user(password: "é" * 15)).to be_valid
    end

    it "is rejected when it has appeared in a data breach" do
      stub_pwned_password(password, count: 3)
      user = build_user
      expect(user).not_to be_valid
      expect(user.errors[:password]).to include("has appeared in a known data breach, so choose a different one")
    end

    it "is accepted when Pwned Passwords can't be reached" do
      stub_request(:get, PwnedPasswordsHelpers::RANGE_URL).to_timeout
      expect(build_user).to be_valid
    end

    it "only asks Pwned Passwords when the password is being set" do
      user = build_user.tap(&:save!)
      WebMock::RequestRegistry.instance.reset!
      User.find(user.id).update!(email_address: "new@example.com")
      expect(a_request(:get, PwnedPasswordsHelpers::RANGE_URL)).not_to have_been_made
    end
  end

  describe "deleting an account" do
    fixtures :users, :series, :projects, :drafts, :chapters, :readerships

    it "deletes everything the user wrote, and nothing of anyone else's" do
      other = Project.create!(writer: users(:two), title: "Someone else's novel")
      users(:one).destroy!
      expect(Project.all).to eq([ other ])
      expect([ Series.count, Draft.count, Chapter.count ]).to eq([ 0, 0, 0 ])
    end

    it "keeps the user's pseudonyms in projects they read, without access or a link to them" do
      readerships = [ readerships(:reader), projects(:sequel).readerships.create!(user: users(:two)) ]
      names = readerships.map(&:pseudonym)
      users(:two).destroy!
      expect(readerships.map(&:reload)).to all(have_attributes(user: nil, removed_at: be_present))
      expect(readerships.map(&:pseudonym)).to eq(names)
    end
  end

  describe "18+ confirmation" do
    it "is required on sign-up" do
      user = build_user(adult_confirmation: "0")
      expect(user).not_to be_valid
      expect(user.errors[:adult_confirmation]).to include("is required: Open Book is only for people 18 or older")
    end

    it "is required even when the field is missing" do
      expect(build_user(adult_confirmation: nil)).not_to be_valid
    end

    it "can't be skipped by skipping validations" do
      expect { build_user(adult_confirmation: nil).save!(validate: false) }.to raise_error(ActiveRecord::NotNullViolation)
    end

    it "records when it was given" do
      freeze_time do
        user = build_user.tap(&:save!)
        expect(user.adult_confirmed_at).to eq(Time.current)
      end
    end
  end
end
