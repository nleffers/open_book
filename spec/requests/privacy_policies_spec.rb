require "rails_helper"

RSpec.describe "The privacy page", type: :request do
  fixtures :users

  it "can be read by anyone, signed in or not, and staff" do
    [ nil, users(:one), users(:support), users(:moderator) ].each do |user|
      sign_in_as user if user
      get privacy_policy_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Who can see your writing", user ? "Sign out" : "Sign up")
    end
  end

  it "is linked from sign-up and the bottom of every page" do
    get new_registration_path
    expect(response.body.scan('href="/privacy"').size).to eq(2)
    get new_session_path
    expect(response.body.scan('href="/privacy"').size).to eq(1)
  end
end
