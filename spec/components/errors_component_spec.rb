require "rails_helper"

RSpec.describe ErrorsComponent, type: :component do
  def shown(record) = render_inline(described_class.new(record:, action: "this series from being saved"))

  it "is nothing when there's nothing wrong" do
    expect(shown(Series.new).to_html).to be_blank
  end

  it "says how many things stopped it, and what they are" do
    series = Series.new.tap { _1.errors.add(:title, :blank) }
    shown(series)
    expect(page).to have_css("#error_explanation[autofocus] h2", text: "1 error stopped this series from being saved:")
    expect(page.all("li").map(&:text)).to eq([ "Title can't be blank" ])

    series.errors.add(:base, "It's too much like another one")
    shown(series)
    expect(page).to have_css("h2", text: "2 errors stopped")
  end
end
