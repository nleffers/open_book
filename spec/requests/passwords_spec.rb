require "rails_helper"

RSpec.describe "Password reset", type: :request do
  fixtures :users
  let(:user) { users(:one) }
  let(:token) { user.password_reset_token }

  def reset(password, confirmation = password)
    put password_path(token), params: { password: password, password_confirmation: confirmation }
  end

  it "emails a reset link to a reader who asks for one" do
    expect { post passwords_path, params: { email_address: "one@example.com" } }
      .to have_enqueued_mail(PasswordsMailer, :reset).with(user)
    expect(response).to redirect_to(new_session_path)
  end

  it "gives the same answer for an unknown address, and sends nothing" do
    expect { post passwords_path, params: { email_address: "nobody@example.com" } }.not_to have_enqueued_mail
    expect(response).to redirect_to(new_session_path)
    expect(flash[:notice]).to eq("Password reset instructions sent (if user with that email address exists).")
  end

  it "changes the password and signs out everywhere, which stops live updates" do
    sign_in_as user
    expect { reset("a brand new long password") }.to change { user.sessions.count }.to(0).and have_enqueued_job(DisconnectJob).with(user)
    expect(response).to redirect_to(new_session_path)
    expect(user.reload.authenticate("a brand new long password")).to be_truthy
  end

  it "refuses a link that's invalid" do
    get edit_password_path("not-a-token")
    expect(response).to redirect_to(new_password_path)
    expect(flash[:alert]).to eq("Password reset link is invalid or has expired.")
  end

  it "refuses a link that has expired" do
    token
    travel(user.password_reset_token_expires_in + 1.second) { reset("a brand new long password") }
    expect(response).to redirect_to(new_password_path)
    expect(user.reload.authenticate("a brand new long password")).to be(false)
  end

  it "says why when the password is too short" do
    reset("too short")
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Password is too short (minimum is 15 characters)")
  end

  it "says why when the password has appeared in a data breach" do
    stub_pwned_password("a brand new long password")
    reset("a brand new long password")
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("known data breach")
  end

  it "says why when the passwords don't match" do
    reset("a brand new long password", "a different long password")
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Password confirmation doesn&#39;t match Password")
  end
end
