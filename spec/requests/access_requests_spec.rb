require "rails_helper"

RSpec.describe "Answering support's request to see an account", type: :request do
  fixtures :users

  let(:writer) { users(:one) }
  let!(:access_request) { writer.access_requests.create!(support_user: users(:support)) }

  def html = Nokogiri::HTML5(response.body)
  def banner = html.at_css("#support_access")

  it "shows the user a banner with Allow and Dismiss on every page" do
    sign_in_as writer
    get root_path
    expect(banner.text).to include("Support has asked to see everything in your account")
    expect(banner.css("button").map(&:text)).to eq([ "Allow", "Dismiss" ])

    sign_in_as users(:two)
    get root_path
    expect(banner).to be_nil
  end

  it "shows a flag instead while support can see the account, until the 24 hours are up" do
    sign_in_as writer
    post access_request_approval_path(access_request)
    expect(access_request.reload.allowed_at).to be_present

    get root_path
    expect(banner.text).to include("Support can see everything in your account")
    expect(banner.css("button")).to be_empty

    travel 25.hours
    get root_path
    expect(banner).to be_nil
  end

  it "takes the banner away when it's dismissed" do
    sign_in_as writer
    post access_request_dismissal_path(access_request)
    expect(access_request.reload).to have_attributes(dismissed_at: be_present, allowed_at: nil)

    get root_path
    expect(banner).to be_nil
  end

  it "only lets the user answer their own, and only once" do
    sign_in_as users(:two)
    post access_request_approval_path(access_request)
    expect(response).to have_http_status(:not_found)

    sign_in_as writer
    post access_request_dismissal_path(access_request)
    post access_request_approval_path(access_request)
    expect(response).to have_http_status(:not_found)
    expect(access_request.reload.allowed_at).to be_nil
  end
end
