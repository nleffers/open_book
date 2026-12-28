require "rails_helper"

RSpec.describe Chapters::WatermarkComponent, type: :component do
  it "repeats the mark, in a tile that's wide enough for it" do
    widths = [ "Support", "Northern Nightingale" ].map do |mark|
      render_inline(described_class.new(mark:))
      expect(page.all("text", visible: :all).map(&:text)).to eq([ mark ] * 3)
      page.find("pattern#watermark", visible: :all)["width"].to_i
    end
    expect(widths).to eq([ 187, 330 ])
  end

  it "fills the sheet with its own pattern, when a page has two" do
    render_inline(described_class.new(mark: "Support", id: "second"))
    expect(page).to have_css("pattern#second", visible: :all)
    expect(page).to have_css("rect[fill='url(#second)']", visible: :all)
  end
end
