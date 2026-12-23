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
