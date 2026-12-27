require "rails_helper"

RSpec.describe "Banning someone from Open Book", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }

  def main = Nokogiri::HTML5(response.body).at_css("main")
  def expect_not_found = expect(response).to(have_http_status(:not_found))

  def reported_comment(readership = nil)
    comment = chapters(:opening).comments.create!(readership:, body: "Rubbish", start_offset: 4, end_offset: 8)
    ReportedComment.for(comment).tap { _1.add_report(by: users(:three), note: "") }
  end

  def ban(user = users(:one)) = Ban.create!(user:, reason: "Rude", reported_comment:)

  describe "by a moderator" do
    before { sign_in_as users(:moderator) }

    it "is done from a report, the writer's own comments too, and says what happens to their projects" do
      entry = reported_comment
      get moderation_reported_comment_path(entry)
      link = main.at_css("a[href='#{new_moderation_reported_comment_app_ban_path(entry)}']")
      expect(link.text).to eq("Ban from Open Book")
      get link["href"]
      expect(main.text).to include("They've written 2 projects")
      post moderation_reported_comment_app_ban_path(entry), params: { ban: { reason: " " } }
      expect(response).to have_http_status(:unprocessable_content)

      expect { post moderation_reported_comment_app_ban_path(entry), params: { ban: { reason: "Rude" } } }
        .to have_enqueued_mail(BansMailer, :banned).and have_enqueued_job(HideProjectsJob).with(users(:one)).and have_enqueued_job(DisconnectJob).with(users(:one)).at(be_within(5.seconds).of(5.seconds.from_now))
      made = Ban.sole
      expect(made).to have_attributes(user: users(:one), readership: nil, reported_comment: entry)
      follow_redirect!
      expect(main.text.squish).to include("Their 2 projects can't be seen by anyone.", "unless they appeal or you lift the ban")
      expect(response.body).not_to match(/The Lighthouse|one@example.com|Ada One/)

      made.send_appeal("Sorry")
      get moderation_bans_path
      expect(main.at_css("li").text.squish).to include("Author Banned from Open Book", "appeal waiting")
      get moderation_ban_path(made)
      expect(main.text).to include("Nothing is deleted while the appeal waits.")
      expect(main.at_css("form[data-turbo-confirm]")["data-turbo-confirm"]).to include("2 projects will be deleted for good a day later")

      post moderation_ban_refusal_path(made)
      follow_redirect!
      expect(main.text).to include("unless you lift the ban")
      post moderation_ban_lift_path(made)
      expect(users(:one)).not_to be_banned
    end

    it "only links to the ban from the comment it was for" do
      first, second = reported_comment(readerships(:reader)), reported_comment(readerships(:reader))
      made = Ban.create!(user: users(:two), reason: "Rude", reported_comment: first)
      get moderation_reported_comment_path(first)
      expect(main.at_css("a[href='#{moderation_ban_path(made)}']").text).to eq("See Open Book ban")
      get moderation_reported_comment_path(second)
      expect(main.text).to include("Banned from Open Book.")
      expect(main.at_css("a[href='#{moderation_ban_path(made)}']")).to be_nil

      made.lift!
      get moderation_reported_comment_path(first)
      expect(main.at_css("a[href='#{new_moderation_reported_comment_app_ban_path(first)}']").text).to eq("Ban from Open Book")
    end

    it "isn't offered for demo accounts, or ones that are gone" do
      entry = reported_comment(readerships(:reader))
      users(:two).update!(demo: true)
      get moderation_reported_comment_path(entry)
      expect(main.text).not_to include("Ban from Open Book")
      post moderation_reported_comment_app_ban_path(entry), params: { ban: { reason: "Rude" } }
      expect_not_found

      users(:two).reload.destroy!
      get new_moderation_reported_comment_app_ban_path(entry)
      expect_not_found
    end
  end

  it "is Not found for anyone else" do
    entry = reported_comment(readerships(:reader))
    [ :one, :support ].each do |name|
      sign_in_as users(name)
      post moderation_reported_comment_app_ban_path(entry), params: { ban: { reason: "Rude" } }
      expect_not_found
    end
    expect(Ban.count).to eq(0)
  end

  describe "for whoever is banned" do
    it "signs them out, and says so when they try to sign in, but only with the right password" do
      sign_in_as users(:one)
      made = ban
      get root_path
      expect(response).to redirect_to(new_session_path)

      sign_in_as users(:one), password: "not the right password"
      expect(flash[:alert]).to eq("Try another email address or password.")
      sign_in_as users(:one)
      expect(flash[:alert]).to include("This account is banned.")
      get root_path
      expect(response).to redirect_to(new_session_path)

      made.lift!
      sign_in_as users(:one)
      get project_path(novel)
      expect(response).to have_http_status(:ok)
    end

    it "lets them appeal without signing in, and says what happens to their projects" do
      made = ban
      link = appeal_path(made.generate_token_for(:appeal))
      get link
      expect(main.text.squish).to include("Your ban from Open Book", "Nobody can see them now.", "unless you appeal before then")
      patch link, params: { ban: { appeal: "Sorry" } }
      follow_redirect!
      expect(main.text).to include("Nothing is deleted while your appeal waits.", "Your appeal has gone to Open Book's moderators.")
      expect(Ban.by_moderators.with_appeal_waiting).to eq([ made ])
      made.reload.turn_down!
      get link
      expect(main.text.squish).to match(/deleted for good after #{1.day.from_now.strftime("%B %-d, %Y")}\./)
    end

    it "shows nothing about projects to someone without any" do
      get appeal_path(ban(users(:two)).generate_token_for(:appeal))
      expect(main.text).not_to include("Your projects")
    end
  end

  describe "for the readers of a banned writer" do
    it "makes the project, its Open Mic chapters and its invites look like they were never there" do
      posting = Posting.create!(chapter: chapters(:opening))
      invitation = novel.invitations.create!(email_address: "new@example.com")
      token = invitation.generate_token_for(:acceptance)
      ban
      sign_in_as users(:two)
      { project_path(novel) => 404, project_draft_path(novel, 1) => 404, project_draft_chapter_path(novel, 1, 1) => 404,
        posting_path(posting) => 404, invitation_path(token) => 404, root_path => 200, postings_path => 200, notifications_path => 200 }.each do |path, status|
        get path
        expect(response.status).to eq(status)
        expect(response.body).not_to include(novel.title)
      end
      post invitation_acceptance_path(token)
      expect_not_found
    end
  end
end
