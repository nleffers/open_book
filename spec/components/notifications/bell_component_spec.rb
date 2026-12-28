require "rails_helper"

RSpec.describe Notifications::BellComponent, type: :component do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  def label
    render_inline(described_class.new(user: users(:one)))
    page.find("#notification_bell")["aria-label"]
  end

  it "has no count while there's nothing new" do
    expect(label).to eq("Notifications")
    expect(page).to have_no_css("span")
  end

  it "counts everything that's waiting together" do
    other = Project.create!(writer: users(:two), title: "Tides")
    other.invitations.create!(email_address: users(:one).email_address)
    chapters(:opening).comments.create!(readership: readerships(:reader), body: "Why twice?", start_offset: 4, end_offset: 8)
    expect(label).to eq("Notifications, 2 unread")
    expect(page).to have_css("span", text: "2")
  end
end
