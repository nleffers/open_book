require "rails_helper"

RSpec.describe "Moderation", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }
  let(:comment) { chapters(:opening).comments.create!(readership: readerships(:reader), body: "Rubbish", start_offset: 4, end_offset: 8) }
  let(:reported_comment) { ReportedComment.for(comment).tap { _1.add_report(by: users(:three), note: "Rude") } }
  let(:page_path) { moderation_reported_comment_path(reported_comment) }

  def main = Nokogiri::HTML5(response.body).at_css("main")
  def header = Nokogiri::HTML5(response.body).at_css("header")

  describe "who gets in" do
    it "keeps out everyone but moderators, support too" do
      get moderation_root_path
      expect(response).to redirect_to(new_session_path)

      { users(:one) => :not_found, users(:support) => :not_found, users(:moderator) => :ok }.each do |user, status|
        sign_in_as user
        [ moderation_root_path, page_path ].each do |path|
          get path
          expect(response).to have_http_status(status)
        end
      end
    end

    it "turns away anything sent by someone who isn't a moderator" do
      sign_in_as users(:one)
      post moderation_reported_comment_closure_path(reported_comment)
      expect(response).to have_http_status(:not_found)
      post moderation_reported_comment_identity_checks_path(reported_comment)
      expect(response).to have_http_status(:not_found)
      delete moderation_reported_comment_comment_path(reported_comment)
      expect(response).to have_http_status(:not_found)
      expect(reported_comment.reload).to have_attributes(closed?: false, comment_up?: true, identity_checks: [])
    end

    it "keeps a moderator to the moderation pages, and lets them sign out" do
      sign_in_as users(:moderator)
      [ root_path, project_path(novel), postings_path, profile_path ].each do |path|
        get path
        expect(response).to redirect_to(moderation_root_path)
      end
      get support_root_path
      expect(response).to have_http_status(:not_found)

      delete session_path
      expect(response).to redirect_to(new_session_path)
    end
  end

  it "lists reported comments, and counts the open ones in the header" do
    reported_comment.add_report(by: users(:one), note: "")
    sign_in_as users(:moderator)
    get moderation_root_path
    expect(main.css("li").sole.text.squish).to include("Rubbish", "Quiet Heron, reported 2 times")
    expect(header.at_css("a[href='#{moderation_reported_comments_path}']").text).to eq("Reports (1)")

    post moderation_reported_comment_closure_path(reported_comment)
    get moderation_root_path
    expect(main.css("li").sole.text).to include("closed")
    expect(header.at_css("a[href='#{moderation_reported_comments_path}']").text).to eq("Reports")
  end

  it "shows the comment and the notes, but not who it was, who reported it or which project it's on" do
    sign_in_as users(:moderator)
    get page_path
    expect(main.text).to include("Quiet Heron", "Rubbish", "Rude")
    [ users(:two), users(:three), users(:one) ].each do |user|
      expect(response.body).not_to include(user.email_address)
      expect(response.body).not_to include(user.name)
    end
    expect(response.body).not_to include(novel.title)
  end

  it "shows what the comment says now, and what it said when it was reported" do
    reported_comment
    comment.update!(body: "Lovely")
    sign_in_as users(:moderator)
    get page_path
    expect(main.at_css(".panel").text).to eq("Lovely")
    expect(main.css("section").first.text.squish).to include("The comment was different then: Rubbish")
  end

  it "shows a moderator who it was once, and logs it each time" do
    sign_in_as users(:moderator)
    2.times do
      post moderation_reported_comment_identity_checks_path(reported_comment)
      expect(response).to redirect_to(page_path)
      follow_redirect!
      expect(main.text).to include("Ben Two", "two@example.com", "moderator@example.com")
      get page_path
      expect(main.text).not_to match(/Ben Two|two@example.com/)
    end
    expect(reported_comment.identity_checks.map(&:moderator)).to eq([ users(:moderator) ] * 2)
  end

  it "says so if the commenter's account has been deleted" do
    reported_comment
    users(:two).destroy!
    sign_in_as users(:moderator)
    post moderation_reported_comment_identity_checks_path(reported_comment)
    follow_redirect!
    expect(main.text).to include("Their account has been deleted.")
  end

  it "deletes the comment, and leaves a note that a moderator did" do
    chapters(:opening).comments.create!(body: "Another one here", start_offset: 4, end_offset: 8)
    sign_in_as users(:moderator)
    2.times { delete moderation_reported_comment_comment_path(reported_comment) }
    expect(comment.reload).to have_attributes(deleted?: true, body: "", deleted_by_moderator: true)

    follow_redirect!
    expect(main.text.squish).to include("Rubbish", "It's been deleted by a moderator. This is what it said when it was last reported.")
    expect(main.text).not_to include("Delete comment")

    sign_in_as users(:one)
    get project_draft_chapter_path(novel, 1, 1)
    expect(main.at_css("#comment_#{comment.id}").text).to include("This comment was deleted by a moderator.")
  end
end
