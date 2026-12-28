require "rails_helper"

RSpec.describe AccessRequests::BannerComponent, type: :component do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:user) { users(:one) }
  let(:request) { user.access_requests.create!(support_user: users(:support)) }

  def banner = render_inline(described_class.new(user: user.reload)).text.squish

  it "is nothing until support asks, or once it's dismissed" do
    expect(banner).to be_blank
    request.dismiss!
    expect(banner).to be_blank
  end

  it "asks, and then says support can see the account, until that ends" do
    request
    expect(banner).to include("Support has asked to see everything in your account")
    expect(page).to have_button("Allow").and have_button("Dismiss")

    request.allow!
    expect(banner).to eq("Support can see everything in your account, without changing anything. That ends in 1 day.")
    expect(page).to have_no_button

    travel(AccessRequest::DURATION + 1.minute) { expect(banner).to be_blank }
  end
end
