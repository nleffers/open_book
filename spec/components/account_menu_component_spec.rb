require "rails_helper"

RSpec.describe AccountMenuComponent, type: :component do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  # What's in the menu for this user, in order.
  def menu(user)
    render_inline(described_class.new(user:))
    page.all("details > div a, details > div button", visible: :all).map(&:text)
  end

  it "has the profile, the display settings and Sign out" do
    expect(menu(users(:one))).to eq([ "Profile", "Dark mode", "Light mode", "A", "A", "A", "Sign out" ])
    expect(page).to have_css("summary", text: "Ada One")
  end

  it "leaves the settings out for the demo, which can't save them" do
    expect(menu(User.new(name: "Demo", demo: true))).to eq([ "Profile", "Sign out" ])
  end

  it "is only Sign out for support and moderators" do
    expect([ users(:support), users(:moderator) ].map { menu(_1) }).to all(eq([ "Sign out" ]))
  end
end
