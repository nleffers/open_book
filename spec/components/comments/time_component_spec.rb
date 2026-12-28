require "rails_helper"

RSpec.describe Comments::TimeComponent, type: :component do
  it "gives the time in UTC, for the browser to change" do
    render_inline(described_class.new(comment: Comment.new(created_at: Time.utc(2026, 12, 1, 15, 4))))
    expect(page).to have_css("button time[datetime='2026-12-01T15:04:00Z']", text: "Dec 1, 2026, 3:04 PM UTC")
  end
end
