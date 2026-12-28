require "rails_helper"

RSpec.describe Projects::BookshelfComponent, type: :component do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  def shelf(*projects) = render_inline(described_class.new(projects:, none: "Nothing here yet."))

  it "has a book for each project, with its title on the spine and the cover" do
    shelf(projects(:novel), projects(:sequel))
    expect(page.all("li.book a").map { _1["href"] }).to eq([ projects(:novel), projects(:sequel) ].map { "/projects/#{_1.id}" })
    expect(page).to have_css(".book-spine", text: "The Lighthouse")
    expect(page.first(".book-front").text.squish).to eq("The Lighthouse A keeper finds a letter addressed to her. Ada One")
  end

  it "keeps a book's color when others come and go" do
    color = -> { page.find("a[href='/projects/#{projects(:sequel).id}']")["class"] }
    shelf(projects(:novel), projects(:sequel))
    before = color.()
    shelf(projects(:sequel))
    expect(color.()).to eq(before)
  end

  it "says so when there are none" do
    shelf
    expect(page).to have_css("p", text: "Nothing here yet.")
    expect(page).to have_no_css("ul")
  end
end
