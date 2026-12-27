require "rails_helper"

RSpec.describe "Sign-in and sign-out", type: :request do
  fixtures :users
  let(:user) { users(:one) }

  it "shows the sign-in form" do
    get new_session_path
    expect(response).to have_http_status(:ok)
  end

  it "signs in with the right password" do
    sign_in_as user
    expect(response).to redirect_to(root_path)

    follow_redirect!
    expect(response.body).to include(user.name, "Sign out")
  end

  it "refuses the wrong password" do
    sign_in_as user, password: "wrong password"
    expect(response).to redirect_to(new_session_path)

    follow_redirect!
    expect(response.body).to include("Try another email address or password.")
  end

  it "refuses a request without an email address or password" do
    [ {}, { email_address: "one@example.com" }, { password: "a guess" }, { email_address: { not: "text" }, password: "a guess" } ].each do |params|
      post(session_path, params:)
      expect(response).to redirect_to(new_session_path)
      expect(flash[:alert]).to eq("Try another email address or password.")
    end
  end

  it "signs out, ending the session" do
    sign_in_as user
    expect { delete session_path }.to change(user.sessions, :count).by(-1)
    expect(response).to redirect_to(new_session_path)

    get root_path
    expect(response).to redirect_to(new_session_path)
  end

  describe "ending by itself" do
    it "is 30 days after signing in, however much it's used" do
      sign_in_as user
      expect(response.headers["Set-Cookie"].to_s[/session_id=[^"]*?expires=([^;]+)/, 1].to_time).to be_within(1.minute).of(30.days.from_now)

      travel 29.days
      get root_path
      expect(response).to have_http_status(:ok)
      travel 1.day + 1.minute
      get profile_path
      expect(response).to redirect_to(new_session_path)

      sign_in_as user
      expect(response).to redirect_to(profile_url)
    end

    it "is 24 hours after for support, who then need both steps again" do
      sign_in_as users(:support)
      travel 23.hours
      get support_root_path
      expect(response).to have_http_status(:ok)
      travel 61.minutes
      get support_root_path
      expect(response).to redirect_to(new_session_path)

      post session_path, params: { email_address: users(:support).email_address, password: "plum-harbour-kettle-8317" }
      get support_root_path
      expect(response).to redirect_to(new_authenticator_path)
    end
  end

  it "goes to the home page after signing in, if they were sending a form when it ended" do
    patch profile_path, params: { user: { name: "Someone" } }
    expect(response).to redirect_to(new_session_path)
    sign_in_as user
    expect(response).to redirect_to(root_path)
  end
end
