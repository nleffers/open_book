require "rails_helper"

RSpec.describe "Where someone is signed in", type: :request do
  fixtures :users
  include ActiveJob::TestHelper

  let(:user) { users(:one) }
  let(:phone) { "Mozilla/5.0 (iPhone; CPU iPhone OS 18_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.1 Mobile/15E148 Safari/604.1" }
  let!(:other) { user.sessions.create!(user_agent: phone, ip_address: "203.0.113.7", created_at: 3.days.ago) }

  def section
    get profile_path
    Nokogiri::HTML(response.body).css("section").find { |section| section.at_css("h2").text == "Where you're signed in" }
  end

  it "is on their profile, without ones that have ended or are someone else's" do
    user.sessions.create!(ip_address: "203.0.113.8", created_at: 31.days.ago)
    users(:two).sessions.create!(ip_address: "203.0.113.9")
    sign_in_as user

    here, there = section.css("li").map { |item| item.text.squish }
    expect(section.css("li").size).to eq(2)
    expect(here).to include("this device").and include("127.0.0.1")
    expect(here).not_to include("Sign out")
    expect(there).to eq("Safari on iPhone Signed in 3 days ago from 203.0.113.7 Sign out")
  end

  it "lets them sign out another device, which stops its live updates" do
    sign_in_as user
    here = user.sessions.where.not(id: other).sole
    expect { delete other_session_path(other) }.to have_enqueued_job(DisconnectJob).with(user)
    expect(response).to redirect_to(profile_path)
    expect(user.sessions).to eq([ here ])
  end

  it "doesn't sign out this device or anyone else's" do
    theirs = users(:two).sessions.create!
    sign_in_as user
    here = user.sessions.where.not(id: other).sole
    [ here, theirs ].each { |session| delete other_session_path(session) }
    expect(Session.where(id: [ here, theirs ]).count).to eq(2)
  end

  it "isn't there for the demo, which everyone shares, or for staff" do
    user.update_columns(demo: true)
    sign_in_as user
    expect(section).to be_nil
    delete other_session_path(other)
    expect(Session).to exist(other.id)

    delete session_path
    sign_in_as users(:support)
    get profile_path
    expect(response).to redirect_to(support_root_path)
  end
end
