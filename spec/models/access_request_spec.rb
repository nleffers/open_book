require "rails_helper"

RSpec.describe AccessRequest, type: :model do
  fixtures :users

  let(:writer) { users(:one) }
  let(:request) { writer.access_requests.create!(support_user: users(:support)) }

  it "is pending until the user allows or dismisses it" do
    expect(AccessRequest.pending).to eq([ request ])

    request.dismiss!
    expect(AccessRequest.pending).to be_empty
    expect(writer).not_to be_support_can_see
  end

  it "lets support see the account for 24 hours from when it's allowed" do
    travel 1.day
    request.allow!
    expect(writer).to be_support_can_see
    expect(request.expires_at).to eq(request.allowed_at + 24.hours)

    travel 24.hours - 1.minute
    expect(writer).to be_support_can_see

    travel 2.minutes
    expect(writer).not_to be_support_can_see
  end

  it "stays when either account is deleted, as the log" do
    request.allow!
    writer.destroy!
    users(:support).destroy!
    expect(request.reload).to have_attributes(user: nil, support_user: nil)
  end
end
