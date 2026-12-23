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

  it "signs out, ending the session" do
    sign_in_as user
    expect { delete session_path }.to change(user.sessions, :count).by(-1)
    expect(response).to redirect_to(new_session_path)

    get root_path
    expect(response).to redirect_to(new_session_path)
  end
end
