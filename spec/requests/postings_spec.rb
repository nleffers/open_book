require "rails_helper"

RSpec.describe "Open Mic", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }
  let(:storm) { chapters(:storm) }
  let(:turbo) { { "Accept" => "text/vnd.turbo-stream.html, text/html" } }

  def share(chapter, **attributes)
    Posting.create!(chapter:, **attributes)
  end

  def html = Nokogiri::HTML5(response.body)

  describe "the list" do
    it "needs sign-in" do
      get postings_path
      expect(response).to redirect_to(new_session_path)
    end

    it "is linked from the header" do
      sign_in_as users(:four)
      get root_path
      expect(html.at_css("header a[href='/open_mic']").text).to eq("Open Mic")
    end

    it "shows the posting title if there is one, the project's title and the pen name or Anonymous, newest first" do
      share(storm, title: "Night shift", show_pen_name: true)
      travel 1.minute
      share(chapters(:opening))
      sign_in_as users(:four)
      get postings_path
      expect(html.css("main li").map { |item| item.css("span").map(&:text) }).to eq([
        [ "The Lighthouse", "by Anonymous" ],
        [ "Night shift", "The Lighthouse", "by Ada One" ]
      ])
      expect(response.body).not_to include("one@example.com")
    end

    it "shows 25 to a page, with numbered pages" do
      26.times { |i| share(drafts(:second).chapters.create!(position: i + 1, body_html: "<p>Text</p>")) }
      sign_in_as users(:four)
      get postings_path
      expect(html.css("main li").size).to eq(25)
      expect(html.at_css("nav[aria-label=Pages] a[aria-label='Page 2']")["href"]).to eq("/open_mic?page=2")
      get postings_path(page: 2)
      expect(html.css("main li").size).to eq(1)
    end
  end

  describe "reading one" do
    let!(:posting) { share(storm) }

    it "gives each page its own live subscriptions" do
      sign_in_as users(:four)
      pages = Array.new(2) { get(posting_path(posting)) && html.css("turbo-cable-stream-source").map { |source| source["data-page"] } }
      expect(pages.map(&:size)).to eq([ 2, 2 ])
      expect(pages.map(&:uniq).flatten.compact.uniq.size).to eq(2)
    end

    it "gives a reader new to the project a reader record and pseudonym, shown in the watermark" do
      sign_in_as users(:four)
      expect { get posting_path(posting) }.to change(Readership, :count).by(1)
      readership = Readership.last
      expect(readership).to have_attributes(project: novel, user: users(:four), open_mic: true)
      expect(html.at_css(".sheet > [aria-hidden=true]").text).to include(readership.pseudonym)
      expect(html.at_css("[data-passage-viewer-value]")["data-passage-viewer-value"]).to eq(readership.id.to_s)
      expect { get posting_path(posting) }.not_to change(Readership, :count)
    end

    it "uses an invited reader's own pseudonym, and gives the writer none, and no copy guard or watermark" do
      sign_in_as users(:two)
      expect { get posting_path(posting) }.not_to change(Readership, :count)
      expect(html.at_css(".sheet > [aria-hidden=true]").text).to include("Quiet Heron")

      sign_in_as users(:one)
      expect { get posting_path(posting) }.not_to change(Readership, :count)
      expect(html.at_css("[data-controller=no-copy]")).to be_nil
      expect(html.at_css(".sheet > [aria-hidden=true]")).to be_nil
    end

    it "lets anyone signed in read the chapter and its comments, including ones from when it was only private" do
      storm.comments.create!(readership: readerships(:reader), body: "Before it was public", start_offset: 0, end_offset: 2)
      sign_in_as users(:four)
      get posting_path(posting)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("By morning the stairs were wet.")
      expect(response.body).to include("Before it was public")
      expect(html.at_css("form#new_comment, #comment_form form")["action"]).to eq("/open_mic/#{posting.id}/comments")
    end

    it "only shows the one chapter, with no way into the project" do
      sign_in_as users(:four)
      get posting_path(posting)
      expect(html.css("main a").map { |link| link["href"] }).to eq([ "/open_mic" ])
      get project_path(novel)
      expect(response).to have_http_status(:not_found)
      get project_draft_chapter_path(novel, 1, storm.position)
      expect(response).to have_http_status(:not_found)
    end

    it "shows the writer an Open Mic reader's pseudonym only, and an invited reader's email address as before" do
      open_mic = posting.readership_for(users(:four))
      storm.comments.create!(readership: open_mic, body: "From Open Mic", start_offset: 0, end_offset: 2)
      storm.comments.create!(readership: readerships(:reader), body: "Invited", start_offset: 0, end_offset: 2)
      storm.comments.first.votes.create!(readership: readerships(:reader), agree: true)
      storm.comments.last.votes.create!(readership: open_mic, agree: true)
      sign_in_as users(:one)

      [ posting_path(posting), project_draft_chapter_path(novel, 1, storm.position) ].each do |path|
        get path
        expect(response.body).to include(open_mic.pseudonym)
        expect(response.body).not_to include("four@example.com")
        expect(response.body).to include("two@example.com")
      end
    end

    it "is gone once the writer takes it off Open Mic" do
      posting.destroy!
      sign_in_as users(:four)
      get posting_path(posting)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "commenting and voting" do
    let!(:posting) { share(storm) }

    def comment(body = "Lovely")
      post posting_comments_path(posting), params: { comment: { body:, start_offset: 0, end_offset: 2 } }, headers: turbo
    end

    it "saves a comment under the reader record they got by opening the chapter, and sends back the Open Mic form" do
      sign_in_as users(:four)
      get posting_path(posting)
      readership = Readership.find_by!(user: users(:four))
      expect { comment }.not_to change(Readership, :count)
      expect(Comment.last).to have_attributes(chapter: storm, readership:)
      expect(response.body).to include('action="replace"').and include("/open_mic/#{posting.id}/comments")
    end

    it "uses an invited reader's own reader record, and the writer comments as Author" do
      sign_in_as users(:two)
      expect { comment }.not_to change(Readership, :count)
      expect(Comment.last.readership).to eq(readerships(:reader))

      sign_in_as users(:one)
      comment
      expect(Comment.last.readership).to be_nil
    end

    it "lets a reader vote, change it and take it back" do
      writers = storm.comments.create!(body: "From the writer", start_offset: 0, end_offset: 2)
      sign_in_as users(:four)
      get posting_path(posting)
      patch posting_comment_vote_path(posting, writers), params: { vote: { agree: true } }, headers: turbo
      expect(writers.votes.sole).to have_attributes(agree: true, readership: Readership.find_by!(user: users(:four), open_mic: true))

      patch posting_comment_vote_path(posting, writers), params: { vote: { agree: false } }, headers: turbo
      expect(writers.votes.sole.agree).to be(false)
      expect(response.body).to include("/open_mic/#{posting.id}/comments/#{writers.id}/vote")

      delete posting_comment_vote_path(posting, writers), headers: turbo
      expect(writers.votes).to be_empty
    end

    it "doesn't let the writer vote" do
      comment_by_reader = storm.comments.create!(readership: readerships(:reader), body: "Hi", start_offset: 0, end_offset: 2)
      sign_in_as users(:one)
      patch posting_comment_vote_path(posting, comment_by_reader), params: { vote: { agree: true } }, headers: turbo
      expect(response).to have_http_status(:not_found)
    end

    it "is closed once the chapter is back to private, except to its readers" do
      posting.destroy!
      sign_in_as users(:four)
      comment
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "the writer sharing a chapter" do
    def form_path = new_project_draft_chapter_posting_path(novel, 1, storm.position)
    def posting_path_for_writer = project_draft_chapter_posting_path(novel, 1, storm.position)

    it "offers it on the draft page, and saves the posting title and pen name choice" do
      sign_in_as users(:one)
      get project_draft_path(novel, 1)
      expect(html.at_css("a[href='#{form_path}']").text).to eq("Share on Open Mic")

      get form_path
      expect(response.body).to include("Show my pen name, Ada One")
      post posting_path_for_writer, params: { posting: { title: "Night shift", show_pen_name: "1" } }
      expect(response).to redirect_to(project_draft_path(novel, 1))
      expect(storm.reload.posting).to have_attributes(title: "Night shift", show_pen_name: true)

      get project_draft_path(novel, 1)
      expect(html.at_css("a[href='#{edit_project_draft_chapter_posting_path(novel, 1, storm.position)}']").text).to eq("On Open Mic")
      get form_path
      expect(response).to redirect_to(edit_project_draft_chapter_posting_path(novel, 1, storm.position))
    end

    it "lets them change it, and take it off Open Mic" do
      posting = share(storm)
      sign_in_as users(:one)
      patch posting_path_for_writer, params: { posting: { title: "Renamed" } }
      expect(posting.reload.title).to eq("Renamed")
      delete posting_path_for_writer
      expect(Posting.exists?(posting.id)).to be(false)
    end

    it "is only for the writer" do
      share(storm)
      sign_in_as users(:two)
      get edit_project_draft_chapter_posting_path(novel, 1, storm.position)
      expect(response).to have_http_status(:not_found)
      delete posting_path_for_writer
      expect(response).to have_http_status(:not_found)
      expect(storm.reload.posting).to be_present
    end
  end
end
