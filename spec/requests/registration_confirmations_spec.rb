require "rails_helper"

RSpec.describe "Confirming the address someone signed up with", type: :request do
  fixtures :users

  let(:user) { users(:one).tap { _1.update!(email_address_confirmed_at: nil) } }
  let(:token) { user.generate_token_for(:registration_confirmation) }

  def confirm(password = "plum-harbour-kettle-8317") = patch(registration_confirmation_path(token), params: { user: { password: } })
  def confirmed? = user.reload.email_address_confirmed_at?

  it "takes the password as well as the link, and signs them in, on the page they first asked for" do
    get root_path(from: "invite")
    get registration_confirmation_path(token)
    expect(response.body).to include("one@example.com")
    expect(confirmed?).to be(false)

    confirm "not the right password"
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Password is invalid")
    expect(confirmed?).to be(false)
    expect(user.sessions).to be_empty

    confirm
    expect(response).to redirect_to(root_url(from: "invite"))
    expect(confirmed?).to be(true)
    follow_redirect!
    expect(response.body).to include("Welcome to Open Book.", "Ada One")
  end

  it "is needed before signing in, which sends a new link, but only with the right password" do
    expect { sign_in_as user, password: "not the right password" }.not_to have_enqueued_mail
    expect(flash[:alert]).to eq("Try another email address or password.")

    expect { sign_in_as user }.to have_enqueued_mail(RegistrationsMailer, :confirm).with(user)
    expect(flash[:alert]).to include("Confirm your email address first.")
    expect(user.sessions).to be_empty

    confirm
    delete session_path
    expect { sign_in_as user }.not_to have_enqueued_mail
    expect(response).to redirect_to(root_path)
  end

  it "works while trying the demo" do
    users(:four).update!(demo: true, email_address: "demo@example.com")
    post demo_session_path
    confirm
    expect(confirmed?).to be(true)
  end

  it "can be done by resetting the password, which also keeps out whoever signed up with the address" do
    token
    put password_path(user.password_reset_token), params: { password: "a brand new long password", password_confirmation: "a brand new long password" }
    expect(confirmed?).to be(true)
    confirm
    expect(response).to have_http_status(:not_found)
    sign_in_as user
    expect(flash[:alert]).to eq("Try another email address or password.")
    sign_in_as user, password: "a brand new long password"
    expect(response).to redirect_to(root_path)
  end

  it "keeps the time it was first confirmed when the password is reset later" do
    expect { put password_path(users(:two).password_reset_token), params: { password: "a brand new long password", password_confirmation: "a brand new long password" } }
      .not_to change { users(:two).reload.email_address_confirmed_at }
  end

  describe "a link that doesn't work" do
    def expect_not_found(token)
      get registration_confirmation_path(token)
      expect(response).to have_http_status(:not_found)
      expect(response.body).to include("This link doesn't work")
      patch registration_confirmation_path(token), params: { user: { password: "plum-harbour-kettle-8317" } }
      expect(response).to have_http_status(:not_found)
    end

    it "has been used, was sent before the password changed, is more than 7 days old, or has been tampered with" do
      expect_not_found "#{token}x"
      travel(7.days + 1.second) { expect_not_found token }
      confirm
      expect_not_found token

      user.reload.update!(email_address_confirmed_at: nil)
      link = user.generate_token_for(:registration_confirmation)
      user.update!(password: "a brand new long password")
      expect_not_found link
    end
  end
end
