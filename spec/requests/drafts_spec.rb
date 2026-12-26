require "rails_helper"

RSpec.describe "Drafts", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships
  let(:novel) { projects(:novel) }

  describe "reading" do
    it "shows the writer every chapter, and lets them choose what's viewable" do
      sign_in_as users(:one)
      get project_draft_path(novel, 1)
      expect(response.body).to include("The Letter", "The Storm", "Readers can see the chapters you tick.")
    end

    it "shows a reader only the viewable chapters" do
      sign_in_as users(:two)
      get project_draft_path(novel, 1)
      expect(response.body).to include("The Letter")
      expect(response.body).not_to include("The Storm")
      expect(response.body).not_to include("Readers can see")
    end

    it "shows a reader which chapters they've read, and nobody else" do
      users(:two).chapter_reads.create!(chapter: chapters(:opening))
      marks = [ users(:two), users(:one) ].map do |user|
        sign_in_as user
        get project_draft_path(novel, 1)
        Nokogiri::HTML5(response.body).css("main span").count { |span| span.text == "Read" }
      end
      expect(marks).to eq([ 1, 0 ])
    end

    it "shows the writer and readers what's new, in the list and on the chapter" do
      drafts(:second).add_chapters([ { title: "The Letter", body_html: "<p>The lamp had gone out.</p>" }, { title: "The Harbour", body_html: "<p>Nobody came.</p>" } ])
      drafts(:second).make_viewable_only(drafts(:second).chapters.ids)

      [ users(:one), users(:two) ].each do |user|
        sign_in_as user
        get project_draft_path(novel, 2)
        page = Nokogiri::HTML5(response.body)
        expect(page.css("main").text).to include("New and updated since draft 1.")
        expect(page.css("main li span").map(&:text)).to eq([ "Updated", "New" ])
        get project_draft_chapter_path(novel, 2, 1)
        expect(response.body).to include("Updated since draft 1")
        get project_draft_path(novel, 1)
        expect(response.body).not_to include("since draft")
      end
    end

    it "doesn't tell a reader that something is new if they can't see it" do
      drafts(:second).add_chapters([ { title: "The Letter", body_html: chapters(:opening).body_html }, { title: "The Harbour", body_html: "<p>Nobody came.</p>" } ])
      drafts(:second).make_viewable_only([ drafts(:second).chapters.first.id ])
      sign_in_as users(:two)
      get project_draft_path(novel, 2)
      expect(response.body).not_to include("since draft")
    end

    it "isn't found by a reader when nothing in it is viewable" do
      sign_in_as users(:two)
      get project_draft_path(novel, 2)
      expect(response).to have_http_status(:not_found)
    end

    it "isn't found by a removed reader or a stranger" do
      [ users(:three), users(:four) ].each do |user|
        sign_in_as user
        get project_draft_path(novel, 1)
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe "pasting one" do
    def paste(html, form: "Novel or other book")
      post project_drafts_path(novel), params: { draft: { manuscript: html, form: } }
    end

    it "starts a new draft that readers can't see yet" do
      sign_in_as users(:one)
      get project_path(novel)
      expect(response.body).to include(new_project_draft_path(novel))
      expect { paste "<p>It <em>rained</em>.</p><p><br></p><p class=\"text-center\">She left.</p>" }.to change(novel.drafts, :count).by(1)

      draft = novel.drafts.last
      expect(response).to redirect_to(project_draft_path(novel, draft.number))
      expect(draft.chapters.map { |chapter| [ chapter.position, chapter.title, chapter.viewable ] }).to eq([ [ 1, nil, false ] ])
      expect(draft.chapters.first.body_html).to eq("<p>It <em>rained</em>.</p><p><br></p><p class=\"text-center\">She left.</p>")
    end

    it "splits it into chapters" do
      sign_in_as users(:one)
      paste "<p>Chapter 1: The Letter</p><p>One.</p><p>Chapter 2</p><p>Two.</p>"
      expect(novel.drafts.last.chapters.map(&:display_title)).to eq([ "1. The Letter", "Chapter 2" ])
    end

    it "calls them what the writer says it is" do
      sign_in_as users(:one)
      paste "<p>INT. LIGHTHOUSE - NIGHT</p><p>One.</p><p>EXT. HARBOUR - DAY</p><p>Two.</p>", form: "Screenplay or TV script"
      follow_redirect!
      expect(response.body).to include("Scenes saved.", "Readers can see the scenes you tick.", "2. EXT. HARBOUR - DAY")

      paste "<p>One.</p>", form: "Poems"
      follow_redirect!
      expect(response.body).to include("Poems saved.", "Poem 1")
    end

    it "asks what it is, and keeps the text" do
      sign_in_as users(:one)
      expect { paste "<p>It <em>rained</em>.</p><script>alert(1)</script>", form: "" }.not_to change(Draft, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Choose what you&#39;re pasting", "<p>It <em>rained</em>.</p></div>")
    end

    it "cleans what the browser sends" do
      sign_in_as users(:one)
      paste %(<p onclick="alert(1)" class="fixed inset-0">Hi<script>alert(1)</script><img src=x onerror=alert(1)></p>)
      expect(novel.drafts.last.chapters.first.body_html).to eq("<p>Hi</p>")
    end

    it "refuses an empty one, without using up a number" do
      sign_in_as users(:one)
      [ "", "<p><br></p>", "<p>&nbsp;</p>" ].each do |html|
        expect { paste html }.not_to change { [ Draft.count, novel.reload.last_draft_number ] }
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("There&#39;s nothing in the box yet")
      end
    end

    it "keeps the text out of the logs" do
      filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
      expect(filter.filter(draft: { manuscript: "It rained." })).to eq(draft: { manuscript: "[FILTERED]" })
    end

    it "is only for the writer" do
      [ users(:two), users(:four) ].each do |user|
        sign_in_as user
        get new_project_draft_path(novel)
        expect(response).to have_http_status(:not_found)
        expect { paste "<p>Mine.</p>" }.not_to change(Draft, :count)
        expect(response).to have_http_status(:not_found)
      end
      sign_in_as users(:two)
      get project_path(novel)
      expect(response.body).not_to include("Paste a draft")
    end
  end

  describe "choosing what's viewable" do
    def choose(*chapters)
      patch project_draft_viewable_chapters_path(novel, 1), params: { draft: { viewable_chapter_ids: [ "", *chapters.map(&:id) ] } }
    end

    it "shows the ticked chapters and hides the rest" do
      sign_in_as users(:one)
      choose chapters(:storm)
      expect(response).to redirect_to(project_draft_path(novel, 1))
      expect(drafts(:first).chapters.viewable).to eq([ chapters(:storm) ])
    end

    it "can hide every chapter" do
      sign_in_as users(:one)
      choose
      expect(drafts(:first).chapters.viewable).to be_empty
    end

    it "can't reach chapters in another draft" do
      other = drafts(:second).chapters.create!(position: 1, body_html: "")
      sign_in_as users(:one)
      choose other
      expect(other.reload.viewable).to be(false)
    end

    it "is only for the writer" do
      sign_in_as users(:two)
      choose chapters(:storm)
      expect(response).to have_http_status(:not_found)
      expect(chapters(:storm).reload.viewable).to be(false)
    end
  end
end
