require "rails_helper"

RSpec.describe "Chapters", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  def status_for(user, position)
    sign_in_as user
    get project_draft_chapter_path(projects(:novel), 1, position)
    response.status
  end

  it "shows the writer every chapter" do
    expect([ 1, 2 ].map { |position| status_for(users(:one), position) }).to eq([ 200, 200 ])
  end

  it "shows a reader a viewable chapter, but not a hidden one" do
    expect(status_for(users(:two), 1)).to eq(200)
    expect(response.body).to include("The Letter")
    expect(status_for(users(:two), 2)).to eq(404)
  end

  it "isn't found by a removed reader or a stranger" do
    expect(status_for(users(:three), 1)).to eq(404)
    expect(status_for(users(:four), 1)).to eq(404)
  end

  describe "the reading page" do
    let(:draft) { drafts(:first) }

    it "shows the text with its formatting" do
      draft.chapters.create!(position: 3, title: "The Stairs", body_html: "<p>She <em>ran</em>.</p>", viewable: true)
      status_for(users(:two), 3)
      expect(response.body).to include("<p>She <em>ran</em>.</p>")
    end

    it "cleans the text again, in case something skipped that when it was saved" do
      draft.chapters.create!(position: 3, body_html: "", viewable: true)
      allow_any_instance_of(Chapter).to receive(:body_html).and_return('<p onclick="alert(1)">Hi</p><script>alert(2)</script>')
      status_for(users(:two), 3)
      expect(response.body).to include("<p>Hi</p>")
      expect(response.body).not_to include("alert(")
    end

    it "links to the chapters before and after it, and to every other, but not to hidden ones" do
      [ [ 0, "Prologue" ], [ 4, "The Stairs" ] ].each { |position, title| draft.chapters.create!(position:, title:, body_html: "", viewable: true) }
      status_for(users(:two), 1)
      page = Nokogiri::HTML5(response.body)
      expect(page.at_css("a[rel=prev]")["href"]).to end_with("/chapters/0")
      expect(page.at_css("a[rel=next]")["href"]).to end_with("/chapters/4")
      [ "Chapters", "Chapters, below the text" ].each do |label|
        numbers = page.css("nav[aria-label='#{label}'] ol a")
        expect(numbers.map(&:text)).to eq(%w[ 0 1 4 ])
        expect(numbers.find { |link| link["aria-current"] == "page" }.text).to eq("1")
      end
      expect(response.body).not_to include("The Storm")
    end

    it "shortens a long draft's numbers to the first, the last and the ones near this chapter" do
      (3..12).each { |position| draft.chapters.create!(position:, body_html: "", viewable: true) }
      numbers = ->(position) do
        status_for(users(:one), position)
        Nokogiri::HTML5(response.body).css("nav[aria-label=Chapters] li").map { |item| item.text.strip }
      end
      expect(numbers.(6)).to eq(%w[ 1 … 4 5 6 7 8 … 12 ])
      expect(numbers.(1)).to eq(%w[ 1 2 3 … 12 ])
      # "…" never stands for just one chapter.
      expect(numbers.(5)).to eq(%w[ 1 2 3 4 5 6 7 … 12 ])
    end

    it "gives each page its own live subscriptions, so leaving one can't end the next one's" do
      pages = Array.new(2) do
        status_for(users(:two), 1)
        Nokogiri::HTML5(response.body).css("turbo-cable-stream-source").map { |source| source["data-page"] }
      end
      # Being removed, comments and the bell.
      expect(pages.map(&:size)).to eq([ 3, 3 ])
      expect(pages.map(&:uniq).flatten).to match([ be_present, be_present ])
      expect(pages.first).not_to include(pages.last.first)
    end

    it "names the project, its writer and the draft, and links to the project and the draft" do
      users(:one).update!(pen_name: "A. Keeper")
      status_for(users(:two), 1)
      project = Nokogiri::HTML5(response.body).at_css("aside")
      expect(project.css("p").map(&:text)).to eq([ "The Lighthouse", "by A. Keeper", "Draft 1" ])
      expect(project.css("a").map { |link| link["href"] }).to eq([ project_path(projects(:novel)), project_draft_path(projects(:novel), 1) ])
    end

    it "has a reader's pseudonym across it, and isn't printed" do
      status_for(users(:two), 1)
      expect(response.body).to include(readerships(:reader).pseudonym, "no-copy", "print:hidden", "This chapter can't be printed.")
      expect(response.body).not_to include(users(:two).email_address)
    end

    it "has none of that for the writer" do
      status_for(users(:one), 1)
      expect(response.body).to include("The lamp had gone out twice that week.")
      expect(response.body).not_to include("no-copy")
      expect(response.body).not_to include("This chapter can't be printed.")
      expect(Nokogiri::HTML5(response.body).at_css("article").ancestors(".print\\:hidden")).to be_empty
    end
  end

  describe "marking chapters as read" do
    it "happens when a reader opens one, once" do
      expect { 2.times { status_for(users(:two), 1) } }.to change(ChapterRead, :count).by(1)
      expect(users(:two).chapter_reads.map(&:chapter)).to eq([ chapters(:opening) ])
    end

    it "doesn't happen for the writer, or a chapter they can't see" do
      expect { [ users(:one), users(:four) ].each { |user| status_for(user, 1) } }.not_to change(ChapterRead, :count)
      expect { status_for(users(:two), 2) }.not_to change(ChapterRead, :count)
    end

    # Turbo opens a page as soon as the pointer is over its link, which would mark it as read.
    it "doesn't happen just from pointing at a link" do
      [ project_draft_path(projects(:novel), 1), project_draft_chapter_path(projects(:novel), 1, 1) ].each do |path|
        chapters(:storm).update!(viewable: true)
        sign_in_as users(:two)
        get path
        links = Nokogiri::HTML5(response.body).css("a[href*='/chapters/']")
        expect(links).not_to be_empty
        expect(links.map { |link| link.ancestors("[data-turbo-prefetch=false]").any? }).to all(be(true))
      end
    end
  end

  it "falls back to the position when there's no title" do
    chapters(:opening).update!(title: "")
    status_for(users(:two), 1)
    expect(response.body).to include("Chapter 1")
  end
end
