require "rails_helper"

RSpec.describe Session, type: :model do
  fixtures :users

  it "expires after 30 days, or 24 hours for support and moderators" do
    { one: 30.days, support: 24.hours, moderator: 24.hours }.each do |name, lifetime|
      ended = users(name).sessions.create!(created_at: (lifetime + 1.minute).ago)
      going = users(name).sessions.create!(created_at: (lifetime - 1.minute).ago)
      expect(users(name).sessions.expired).to eq([ ended ])
      expect(users(name).sessions.unexpired).to eq([ going ])
    end
  end

  it "is deleted every hour once it's expired" do
    ended = users(:one).sessions.create!(created_at: 31.days.ago)
    going = users(:one).sessions.create!
    task = Rails.application.config_for(:recurring, env: "production")[:delete_expired_sessions]
    expect(task[:schedule]).to start_with("every hour")

    eval(task[:command])
    expect(described_class.where(id: [ ended, going ])).to eq([ going ])
  end
end
