require "rails_helper"

RSpec.describe "Pages that need sign-in", type: :request do
  fixtures :users

  it "sends a signed-out visitor to sign in" do
    get root_path
    expect(response).to redirect_to(new_session_path)
  end

  it "returns there after signing in" do
    get root_path
    sign_in_as users(:one)
    expect(response).to redirect_to(root_url)
  end

  it "shows the home page when signed in" do
    sign_in_as users(:one)
    get root_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("one@example.com")
  end
end
