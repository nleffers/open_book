require "rails_helper"

RSpec.describe Chapters::ReaderComponent, type: :component do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  def reader(**)
    render_inline(described_class.new(chapter: chapters(:opening), draft: drafts(:first), readership: nil, previous_chapter: nil, next_chapter: nil, **))
    page.find("dialog", visible: :all)
  end

  it "gives a reader the copy guard and their watermark, and the writer neither" do
    expect(reader(readership: readerships(:reader))["data-controller"]).to eq("no-copy")
    expect(page).to have_css("pattern#reader_watermark text", text: "Quiet Heron", visible: :all)

    expect(reader["data-controller"]).to be_nil
    expect(page).to have_no_css("pattern", visible: :all)
  end

  it "links to the chapters before and after, where there are any" do
    reader(next_chapter: chapters(:storm))
    expect(page).to have_css("a[rel=next][href$='/chapters/2']", text: "The Storm", visible: :all)
    expect(page).to have_no_css("a[rel=prev]", visible: :all)

    reader
    expect(page).to have_no_css("nav", visible: :all)
  end
end
