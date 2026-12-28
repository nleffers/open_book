require "rails_helper"

RSpec.describe Chapters::NumbersComponent, type: :component do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:draft) { drafts(:first) }

  def numbers(current)
    chapters = draft.chapters.order(:position).to_a
    render_inline(described_class.new(chapters:, current: chapters.find { _1.position == current }, draft:))
    page.all("li").map(&:text).map(&:strip)
  end

  it "has every chapter of a short draft, with this one marked" do
    expect(numbers(1)).to eq(%w[ 1 2 ])
    expect(page).to have_css("a[aria-current=page]", text: "1", count: 1)
    expect(page).to have_link("2", href: "/projects/#{draft.project.id}/drafts/1/chapters/2")
  end

  it "shortens a long one to the first, the last and two either side of this one" do
    (3..12).each { |position| draft.chapters.create!(position:, body_html: "") }
    expect(numbers(1)).to eq(%w[ 1 2 3 … 12 ])
    expect(numbers(7)).to eq(%w[ 1 … 5 6 7 8 9 … 12 ])
    expect(numbers(12)).to eq(%w[ 1 … 10 11 12 ])
  end

  it "shows a chapter instead of leaving out only one" do
    (3..12).each { |position| draft.chapters.create!(position:, body_html: "") }
    expect(numbers(5)).to eq(%w[ 1 2 3 4 5 6 7 … 12 ])
  end
end
