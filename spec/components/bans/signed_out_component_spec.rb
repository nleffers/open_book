require "rails_helper"

RSpec.describe Bans::SignedOutComponent, type: :component do
  it "says what happened, as an alert" do
    render_inline(described_class.new)
    expect(page).to have_css("[role=alert]", text: "You've been banned from Open Book, and signed out.")
  end
end
