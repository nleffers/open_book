require "rails_helper"

RSpec.describe "Two-step sign-in", type: :request do
  fixtures :users

  let(:secret) { ROTP::Base32.random }
  let(:moderator) { users(:moderator) }

  def sign_in(user)
    post session_path, params: { email_address: user.email_address, password: "plum-harbour-kettle-8317" }
  end

  def code(secret, at: Time.current)
    ROTP::TOTP.new(secret).at(at)
  end

  def enter(code)
    post second_step_path, params: { otp: code }
  end

  def expect_no_way_in
    get moderation_root_path
    expect(response).to redirect_to(new_second_step_path)
  end

  describe "the first time" do
    before { sign_in moderator }

    it "asks them to set up an app, then lets them in" do
      get root_path
      follow_redirect!
      expect(response).to redirect_to(new_authenticator_path)
      follow_redirect!
      shown = response.body[%r{<code[^>]*>([^<]+)</code>}, 1].delete(" ")
      expect(response.body).to include("aria-label=\"QR code\"", "otpauth://totp/Open%20Book:moderator%40example.com?secret=#{shown}")

      post authenticator_path, params: { otp: code(shown, at: 5.minutes.ago) }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("That code isn&#39;t right", shown.scan(/.{4}/).join(" "))
      expect(moderator.reload.otp_secret).to be_nil

      post authenticator_path, params: { otp: code(shown) }
      expect(moderator.reload.otp_secret).to eq(shown)
      expect(response).to redirect_to(moderation_root_url)
      get moderation_root_path
      expect(response).to have_http_status(:ok)
    end

    it "keeps the secret encrypted" do
      moderator.update!(otp_secret: secret)
      expect(User.connection.select_value("SELECT otp_secret FROM users WHERE id = #{moderator.id}")).not_to include(secret)
    end
  end

  describe "after that" do
    before do
      moderator.update!(otp_secret: secret)
      sign_in moderator
    end

    it "asks for a code, then goes to the page they wanted" do
      get moderation_bans_path
      expect(response).to redirect_to(new_second_step_path)
      follow_redirect!
      expect(response.body).to include("Enter your code", "Sign out")
      expect(response.body).not_to include("Reports", "Appeals")

      enter "#{code(secret).first(3)} #{code(secret).last(3)}"
      expect(response).to redirect_to(moderation_bans_url)
      get new_second_step_path
      expect(response).to redirect_to(root_path)
    end

    it "refuses a wrong code, and nothing opens without a right one" do
      [ code(secret, at: 2.minutes.ago), code(secret, at: 2.minutes.from_now), "", "abc", nil ].each do |wrong|
        enter wrong
        expect(response).to have_http_status(:unprocessable_content)
      end
      expect_no_way_in
      post moderation_reported_comment_closure_path(1)
      expect(response).to redirect_to(new_second_step_path)
    end

    it "accepts each code once, until 30 seconds after the app stops showing it" do
      travel_to Time.utc(2027, 1, 5, 12, 0, 15)
      sign_in moderator
      shown = code(secret)
      travel_to Time.utc(2027, 1, 5, 12, 0, 59)
      enter shown
      expect(response).to redirect_to(root_url)

      sign_in moderator
      enter shown
      expect(response).to have_http_status(:unprocessable_content)
      travel 1.minute
      enter code(secret, at: 1.minute.ago)
      expect(response).to have_http_status(:unprocessable_content)
      expect_no_way_in
    end

    it "doesn't let them set up another app instead" do
      get new_authenticator_path
      expect(response).to redirect_to(new_second_step_path)
      expect { post authenticator_path, params: { otp: code(secret) } }.not_to change { moderator.reload.otp_secret }
      expect(response).to redirect_to(new_second_step_path)
      expect_no_way_in
    end

    it "needs a new code for each sign-in, and after a password reset" do
      enter code(secret)
      sign_in moderator
      expect_no_way_in
      put password_path(moderator.password_reset_token), params: { password: "a brand new long password", password_confirmation: "a brand new long password" }
      post session_path, params: { email_address: moderator.email_address, password: "a brand new long password" }
      expect_no_way_in
    end

    it "stops after 20 tries in a day, by account" do
      cache = ActiveSupport::Cache::MemoryStore.new
      allow(ApplicationController.cache_store).to receive(:increment) { |*args, **options| cache.increment(*args, **options) }
      20.times { enter "abc" }
      expect(response).to have_http_status(:unprocessable_content)
      enter code(secret)
      expect(response).to redirect_to(new_second_step_path)
      expect(flash[:alert]).to eq("Try again tomorrow.")
      expect_no_way_in

      travel 25.hours
      sign_in moderator
      enter code(secret)
      expect(response).to redirect_to(root_url)
    end

    it "can be reset from the console, which signs them out and has them set it up again" do
      enter code(secret)
      moderator.reload.reset_second_step
      get moderation_root_path
      expect(response).to redirect_to(new_session_path)
      sign_in moderator
      get moderation_root_path
      expect(response).to redirect_to(new_authenticator_path)
    end
  end

  it "covers the support pages too, and anyone who was signed in before they were made staff" do
    sign_in users(:support)
    get support_users_path
    expect(response).to redirect_to(new_authenticator_path)

    sign_in users(:two)
    users(:two).update!(moderator: true)
    get moderation_root_path
    expect(response).to redirect_to(new_authenticator_path)
  end

  it "is only for staff" do
    get new_second_step_path
    expect(response).to redirect_to(new_session_path)

    sign_in users(:one)
    get root_path
    expect(response).to have_http_status(:ok)
    [ new_second_step_path, new_authenticator_path ].each do |path|
      get path
      expect(response).to have_http_status(:not_found)
    end
  end
end
