require "rails_helper"

RSpec.describe Bans::DetailsComponent, type: :component do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:ban) { readerships(:reader).bans.create!(reason: "Rude") }

  def details(**) = render_inline(described_class.new(ban:, lift_url: "/lift", refusal_url: "/refuse", **))
  def buttons = page.all("button").map(&:text)

  it "can be lifted, and says until when they can appeal" do
    details
    expect(page).to have_text("Rude").and have_text("None yet. They can send one until")
    expect(buttons).to eq([ "Lift the ban" ])
  end

  it "can have its appeal turned down, after asking if there's a question" do
    ban.send_appeal("Sorry")
    details(refusal_question: "Are you sure?")
    expect(page).to have_text("Sorry")
    expect(buttons).to eq([ "Lift the ban", "Turn down the appeal" ])
    expect(page).to have_css("form[action='/refuse'][data-turbo-confirm='Are you sure?']")

    ban.turn_down!
    details
    expect(page).to have_text("turned down less than a minute ago")
    expect(buttons).to eq([ "Lift the ban" ])
  end

  it "has nothing left to do once it's lifted" do
    ban.lift!
    details
    expect(page).to have_text("lifted less than a minute ago")
    expect(buttons).to be_empty
  end
end
