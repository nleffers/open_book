require "rails_helper"

RSpec.describe "Confirming a new email address", type: :request do
  fixtures :users

  let(:user) { users(:one).tap { _1.update!(unconfirmed_email_address: "new@example.com") } }
  let(:token) { user.generate_token_for(:email_confirmation) }

  def addresses = [ user.reload.email_address, user.unconfirmed_email_address ]

  it "changes nothing until the button is pressed, and works without signing in" do
    get email_confirmation_path(token)
    expect(response.body).to include("new@example.com", "Confirm")
    expect(addresses).to eq([ "one@example.com", "new@example.com" ])

    patch email_confirmation_path(token)
    expect(response).to redirect_to(new_session_path)
    expect(addresses).to eq([ "new@example.com", nil ])

    sign_in_as user
    expect(response).to redirect_to(root_path)
  end

  it "goes back to the profile when signed in" do
    sign_in_as user
    patch email_confirmation_path(token)
    expect(response).to redirect_to(profile_path)
  end

  it "refuses an address another account has taken since" do
    token
    users(:two).update!(email_address: "new@example.com")
    patch email_confirmation_path(token)
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Email address has already been taken")
    expect(addresses).to eq([ "one@example.com", "new@example.com" ])
  end

  describe "a link that doesn't work" do
    def expect_not_found(token)
      get email_confirmation_path(token)
      expect(response).to have_http_status(:not_found)
      expect(response.body).to include("This link doesn't work")
      expect { patch email_confirmation_path(token) }.not_to change { user.reload.email_address }
    end

    it "has been used" do
      patch email_confirmation_path(token)
      expect_not_found token
    end

    it "is for an address that was changed again" do
      token
      user.update!(unconfirmed_email_address: "newer@example.com")
      expect_not_found token
    end

    it "was sent before the password changed" do
      token
      user.update!(password: "a brand new long password")
      expect_not_found token
    end

    it "is more than 7 days old" do
      token
      travel(7.days + 1.second) { expect_not_found token }
    end

    it "has been tampered with" do
      expect_not_found "#{token}x"
    end
  end
end
