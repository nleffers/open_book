require "rails_helper"

RSpec.describe "Banning someone from a project", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }
  let(:reader) { readerships(:reader) }
  let(:posting) { Posting.create!(chapter: chapters(:opening)) }
  let(:open_mic_reader) { posting.readership_for(users(:four)) }

  def main = Nokogiri::HTML5(response.body).at_css("main")
  def ban(readership = reader, **fields) = readership.bans.create!(reason: "Rude", **fields)
  def comment_by(readership) = chapters(:opening).comments.create!(readership:, body: "Rubbish", start_offset: 4, end_offset: 8)
  def appeal_url_for(ban) = appeal_path(ban.generate_token_for(:appeal))
  def expect_not_found = expect(response).to(have_http_status(:not_found))

  describe "by its writer" do
    before { sign_in_as users(:one) }

    it "bans a reader, who's told by email, and lists the ban" do
      get new_project_readership_ban_path(novel, reader)
      expect(main.at_css("form")["action"]).to eq(project_readership_bans_path(novel, reader))
      expect { post project_readership_bans_path(novel, reader), params: { ban: { reason: "Rude" } } }.to have_enqueued_mail(BansMailer, :banned)
      expect(response).to redirect_to(project_ban_path(novel, Ban.sole))
      expect(Ban.sole).to have_attributes(readership: reader, reason: "Rude", by_moderator?: false)

      get project_path(novel)
      expect(main.at_css("#readers").text).not_to include("two@example.com")
      expect(main.at_css("#readers a[href='#{project_ban_path(novel, Ban.sole)}']").text).to eq("Quiet Heron")

      # The page to ban them goes to the ban they have.
      get new_project_readership_ban_path(novel, reader)
      expect(response).to redirect_to(project_ban_path(novel, Ban.sole))
    end

    it "asks for a reason" do
      expect { post project_readership_bans_path(novel, reader), params: { ban: { reason: " " } } }.not_to change(Ban, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(main.at_css("#error_explanation").text).to include("Reason can't be blank")
    end

    it "offers it on readers' comments, but not the writer's own" do
      by_reader, by_writer = comment_by(open_mic_reader), comment_by(nil)
      get project_draft_chapter_path(novel, 1, 1)
      expect(main.at_css("#comment_#{by_reader.id} a[href='#{new_project_readership_ban_path(novel, open_mic_reader)}']").text).to eq("Ban")
      expect(main.css("#comment_#{by_writer.id} a")).to be_empty
      get project_draft_comments_path(novel, 1)
      expect(main.css("li a").map(&:text)).to include("Ban")
    end

    it "never says who an Open Mic reader is" do
      ban(open_mic_reader)
      pages = [ project_ban_path(novel, Ban.sole), project_path(novel), project_draft_chapter_path(novel, 1, 1) ].map { get _1; response.body }
      Ban.sole.send_appeal("Sorry")
      pages += [ project_ban_path(novel, Ban.sole), notifications_path ].map { get _1; response.body }
      pages.each { expect(_1).not_to match(/four@example.com|Di Four/) }
      expect(main.text).to include("#{open_mic_reader.pseudonym} appealed your ban from The Lighthouse")
    end

    it "gives nothing away when two pseudonyms are the same person" do
      open_mic_reader.update!(user: users(:three))
      post project_readership_bans_path(novel, readerships(:removed)), params: { ban: { reason: "Rude" } }
      get new_project_readership_ban_path(novel, open_mic_reader)
      expect(response).to have_http_status(:ok)
      post project_readership_bans_path(novel, open_mic_reader), params: { ban: { reason: "Rude" } }
      follow_redirect!
      expect(response.body).to include("Banned #{open_mic_reader.pseudonym}.")
      expect(main.text).not_to include("Amber Finch")
    end

    it "answers an appeal, and lifts a ban" do
      made = ban.tap { _1.send_appeal("Sorry") }
      get project_ban_path(novel, made)
      expect(main.text).to include("Rude", "Sorry")
      post project_ban_refusal_path(novel, made)
      expect(made.reload.turned_down_at).to be_present
      follow_redirect!
      expect(main.css("button").map(&:text)).to eq([ "Lift the ban" ])

      post main.at_css("form:has(button)")["action"]
      expect(made.reload).not_to be_current
      follow_redirect!
      expect(main.css("button")).to be_empty
    end

    it "doesn't see or change a moderator's ban, only that there is one" do
      made = ban(reported_comment: ReportedComment.for(comment_by(reader)))
      get project_ban_path(novel, made)
      expect_not_found
      post project_ban_lift_path(novel, made)
      expect_not_found
      post project_ban_refusal_path(novel, made)
      expect_not_found
      get project_path(novel)
      expect(main.at_css("#readers").text.squish).to include("Quiet Heron, by a moderator")
    end
  end

  it "is Not found for anyone but the writer" do
    made = ban(open_mic_reader)
    sign_in_as users(:two)
    get new_project_readership_ban_path(novel, readerships(:removed))
    expect_not_found
    post project_readership_bans_path(novel, readerships(:removed)), params: { ban: { reason: "Rude" } }
    expect_not_found
    get project_ban_path(novel, made)
    expect_not_found
    post project_ban_lift_path(novel, made)
    expect_not_found
    expect(made.reload).to be_current
  end

  describe "for whoever is banned" do
    let(:comment) { comment_by(nil) }

    before { comment && posting && ban }

    it "leaves no way in: the project, Open Mic, comments, votes, reports or a new pseudonym" do
      sign_in_as users(:two)
      get project_path(novel)
      expect_not_found
      get project_draft_chapter_path(novel, 1, 1)
      expect_not_found
      get postings_path
      expect(main.text).not_to include("The Lighthouse")
      get posting_path(posting)
      expect_not_found
      post posting_comments_path(posting), params: { comment: { body: "Me again", start_offset: 4, end_offset: 8 } }
      expect_not_found
      patch posting_comment_vote_path(posting, comment), params: { vote: { agree: true } }
      expect_not_found
      get new_posting_comment_report_path(posting, comment)
      expect_not_found
      expect(Readership.current.where(user: users(:two), project: novel)).to be_empty
    end

    it "can't be undone by an invite, and only they find out" do
      sign_in_as users(:one)
      expect { post project_invitations_path(novel), params: { invitation: { email_address: "two@example.com" } } }.to have_enqueued_mail(InvitationsMailer, :invite)
      expect(flash[:notice]).to eq("Invite sent to two@example.com.")
      invitation = novel.invitations.sole
      link = invitation_path(invitation.generate_token_for(:acceptance))

      delete session_path
      get link
      expect(response.body).not_to include("banned")

      sign_in_as users(:two)
      get notifications_path
      expect(main.text).to include("No notifications yet.")
      post invitation_acceptance_path(invitation.generate_token_for(:acceptance))
      expect(response).to redirect_to(%r{/invitations/})
      get link
      expect(main.text).to include("You're banned from this project")
      expect(main.at_css("form")).to be_nil
      expect(users(:two).reading).to be_empty

      Ban.sole.lift!
      get link
      expect(main.at_css("form button").text).to eq("Accept")
    end

    it "still applies after they delete their account and sign up again with the same address" do
      users(:two).reload.destroy!
      post registration_path, params: { user: { name: "Again", email_address: "two@example.com", password: "plum-harbour-kettle-8317", password_confirmation: "plum-harbour-kettle-8317", adult_confirmation: "1" } }
      again = User.find_by!(email_address: "two@example.com").tap { _1.touch(:email_address_confirmed_at) }
      sign_in_as again
      get posting_path(posting)
      expect_not_found
    end
  end

  describe "appealing" do
    let(:made) { ban }

    it "works from the link without signing in, once" do
      get appeal_url_for(made)
      expect(main.text).to include("Your ban from The Lighthouse", "by its writer", "Quiet Heron", "Rude")
      expect(response.body).not_to match(/Ada One|one@example.com/)

      patch appeal_url_for(made), params: { ban: { appeal: " " } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(main.at_css("form")).to be_present

      patch appeal_url_for(made), params: { ban: { appeal: "Sorry" } }
      follow_redirect!
      expect(main.at_css("[role=status]").text).to include("Your appeal has gone to its writer.")
      expect(main.at_css("form")).to be_nil

      patch appeal_url_for(made), params: { ban: { appeal: "Really sorry" } }
      expect(made.reload.appeal).to eq("Sorry")
    end

    it "is over after 30 days, once it's lifted, or with a link that isn't right" do
      link = appeal_url_for(made)
      travel 31.days do
        get link
        expect(main.at_css("[role=status]").text).to include("The time to appeal is over.")
        patch link, params: { ban: { appeal: "Sorry" } }
        expect(made.reload.appeal).to be_nil
      end

      made.lift!
      get link
      expect(main.at_css("[role=status]").text).to include("This ban has been lifted.")
      get appeal_path("nope")
      expect_not_found
    end
  end

  describe "by a moderator" do
    let(:reported_comment) { ReportedComment.for(comment_by(open_mic_reader)).tap { _1.add_report(by: users(:three), note: "") } }

    before { sign_in_as users(:moderator) }

    it "bans the commenter from a report, and answers the appeal" do
      get moderation_reported_comment_path(reported_comment)
      expect(main.at_css("a[href='#{new_moderation_reported_comment_ban_path(reported_comment)}']").text).to eq("Ban from this project")
      post moderation_reported_comment_bans_path(reported_comment), params: { ban: { reason: "Rude" } }
      made = Ban.sole
      expect(made).to have_attributes(readership: open_mic_reader, reported_comment:)
      expect(users(:four)).to be_banned_from(novel)
      get moderation_reported_comment_path(reported_comment)
      expect(main.at_css("a[href='#{moderation_ban_path(made)}']").text).to eq("See project ban")

      made.send_appeal("Sorry")
      get moderation_bans_path
      expect(main.at_css("li").text).to include(open_mic_reader.pseudonym, "appeal waiting")
      expect(Nokogiri::HTML5(response.body).at_css("header").text).to include("Appeals (1)")
      get moderation_ban_path(made)
      expect(main.text).to include("Sorry")
      expect(response.body).not_to match(/The Lighthouse|four@example.com|Di Four/)

      post moderation_ban_refusal_path(made)
      expect(made.reload.turned_down_at).to be_present
      follow_redirect!
      post main.at_css("form:has(button)")["action"]
      expect(made.reload).not_to be_current

      # Once it's lifted, they can be banned again.
      get moderation_reported_comment_path(reported_comment)
      expect(main.text).to include("Ban from this project")
    end

    it "asks for a reason" do
      post moderation_reported_comment_bans_path(reported_comment), params: { ban: { reason: "" } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(Ban.count).to eq(0)
    end

    it "still works once the comment is gone, but not once the project is" do
      reported_comment.comment.remove!
      get new_moderation_reported_comment_ban_path(reported_comment)
      expect(response).to have_http_status(:ok)
      novel.reload.destroy!
      get new_moderation_reported_comment_ban_path(reported_comment)
      expect_not_found
    end

    it "isn't offered for the project's own writer" do
      by_writer = ReportedComment.for(comment_by(nil)).tap { _1.add_report(by: users(:two), note: "") }
      get moderation_reported_comment_path(by_writer)
      expect(main.text).not_to include("Ban from this project")
      get new_moderation_reported_comment_ban_path(by_writer)
      expect_not_found
    end

    it "is only for moderators' own bans" do
      made = ban
      get moderation_ban_path(made)
      expect_not_found
      post moderation_ban_lift_path(made)
      expect_not_found
      sign_in_as users(:one)
      get moderation_bans_path
      expect_not_found
    end
  end
end
