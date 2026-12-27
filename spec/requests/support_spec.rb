require "rails_helper"

RSpec.describe "Support", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:support) { users(:support) }
  let(:writer) { users(:one) }
  let(:novel) { projects(:novel) }

  def html = Nokogiri::HTML5(response.body)
  def allow_support = writer.access_requests.create!(support_user: support).tap(&:allow!)

  describe "who gets in" do
    it "keeps out everyone but support accounts, as if the pages weren't there" do
      get support_root_path
      expect(response).to redirect_to(new_session_path)

      sign_in_as users(:two)
      get support_root_path
      expect(response).to have_http_status(:not_found)
      post support_ticket_closure_path(Ticket.create!(body: "It broke", email_address: "someone@example.com"))
      expect(response).to have_http_status(:not_found)
    end

    it "keeps a support account to the support pages, and lets it sign out" do
      sign_in_as support
      [ root_path, project_path(novel), postings_path, new_project_path ].each do |path|
        get path
        expect(response).to redirect_to(support_root_path)
      end

      delete session_path
      expect(response).to redirect_to(new_session_path)
    end
  end

  describe "tickets" do
    it "lists them newest first, and support can close one" do
      Ticket.create!(body: "First problem", email_address: "a@example.com")
      travel 1.minute
      newer = Ticket.create!(body: "Second problem\nMore detail", email_address: "b@example.com")

      sign_in_as support
      get support_tickets_path
      expect(html.css("main li span.font-semibold").map { _1.text.strip }).to eq([ "Second problem", "First problem" ])

      post support_ticket_closure_path(newer)
      expect(newer.reload).to be_closed
    end
  end

  describe "a user's page" do
    it "finds an account by email address" do
      sign_in_as support
      get support_users_path, params: { email_address: " One@Example.com " }
      expect(response).to redirect_to(support_user_path(writer))

      get support_users_path, params: { email_address: "nobody@example.com" }
      expect(html.at_css("#alert").text).to eq("No account has that email address.")
    end

    it "shows the profile, but not the projects, without access" do
      sign_in_as support
      get support_user_path(writer)
      expect(html.at_css("dl").text).to include("Ada One")
      expect(response.body).not_to include(novel.title)
    end

    it "sends the user the usual password reset email" do
      sign_in_as support
      expect { post support_user_password_reset_path(writer) }.to have_enqueued_mail(PasswordsMailer, :reset).with(writer)
    end

    it "asks the user for access once" do
      sign_in_as support
      expect { 2.times { post support_user_access_requests_path(writer) } }.to change(writer.access_requests, :count).by(1)
      expect(writer.access_requests.last).to have_attributes(support_user: support, allowed_at: nil)
    end
  end

  describe "what's in the account" do
    let(:chapter_path) { support_user_project_draft_chapter_path(writer, novel, 1, 1) }
    let(:paths) { [ support_user_project_path(writer, novel), support_user_project_draft_path(writer, novel, 1), chapter_path ] }

    it "is Not found until the user allows it, and again 24 hours later" do
      sign_in_as support
      paths.each do |path|
        get path
        expect(response).to have_http_status(:not_found)
      end

      allow_support
      paths.each do |path|
        get path
        expect(response).to have_http_status(:ok)
      end

      travel 24.hours + 1.minute
      sign_in_as support
      get chapter_path
      expect(response).to have_http_status(:not_found)
    end

    it "shows the readers, with who is behind each pseudonym" do
      allow_support
      sign_in_as support
      get support_user_project_path(writer, novel)
      expect(html.css("main li").map { _1.text.squish }).to include(
        "Quiet Heron: two@example.com, invited", a_string_starting_with("Amber Finch: three@example.com, invited, removed")
      )
    end

    it "shows a chapter with a Support watermark and no copy guard, and every comment with who wrote it" do
      opening = chapters(:opening)
      made_at = Time.utc(2026, 7, 4, 23, 49)
      opening.comments.create!(readership: readerships(:reader), body: "Why twice?", start_offset: 4, end_offset: 8, created_at: made_at)
      Posting.create!(chapter: opening)
      open_mic = Posting.last.readership_for(users(:four))
      opening.comments.create!(readership: open_mic, body: "Me too", start_offset: 0, end_offset: 3, created_at: made_at + 13.hours)

      allow_support
      sign_in_as support
      get chapter_path
      expect(html.at_css(".sheet > [aria-hidden=true] text").text).to eq("Support")
      expect(html.at_css("[data-controller=no-copy]")).to be_nil
      expect(html.css("#comments li > p:first-child").map { _1.text.squish }).to eq([
        "Quiet Heron (two@example.com) on “lamp” Jul 4, 2026, 11:49 PM UTC", "#{open_mic.pseudonym} (four@example.com, from Open Mic) on “The” Jul 5, 2026, 12:49 PM UTC"
      ].map { _1.delete("“”") })
    end

    it "shows who voted, with everyone's email address, and says when an account was deleted" do
      open_mic = novel.readerships.create!(user: users(:four), open_mic: true)
      gone = novel.readerships.create!(user: users(:three))
      comment = chapters(:opening).comments.create!(readership: nil, body: "Wait and see", start_offset: 4, end_offset: 8)
      [ readerships(:reader), open_mic, gone ].each { |readership| comment.votes.create!(readership:, agree: readership != open_mic) }
      gone.update_columns(user_id: nil)

      allow_support
      sign_in_as support
      get chapter_path
      expect(html.at_css("#comments li").text.squish).to end_with(
        "2 agree: Quiet Heron (two@example.com), #{gone.pseudonym} (a deleted account) 1 disagree: #{open_mic.pseudonym} (four@example.com)"
      )
    end

    it "shows that a comment was edited, and only the note for a deleted one" do
      edited = chapters(:opening).comments.create!(readership: readerships(:reader), body: "Why twice?", start_offset: 4, end_offset: 8)
      edited.update!(body: "Why three times?")
      chapters(:opening).comments.create!(readership: nil, body: "Wait and see", start_offset: 4, end_offset: 8).remove!

      allow_support
      sign_in_as support
      get chapter_path
      expect(html.css("#comments li").map { _1.text.squish }).to match([
        a_string_ending_with("Why three times? (edited)"), a_string_ending_with("This comment was deleted by the commenter.")
      ])
    end
  end
end
