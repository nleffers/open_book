require "rails_helper"
require "axe-rspec"

RSpec.describe "Accessibility", type: :system do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }
  let(:opening) { chapters(:opening) }

  def device_is(scheme)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-color-scheme", value: scheme } ])
  end

  after { device_is "" }

  def sign_in(user)
    visit new_session_path
    fill_in "Email address", with: user.email_address
    fill_in "Password", with: "plum-harbour-kettle-8317"
    click_button "Sign in"
    expect(page).to have_css("header summary")
  end

  def press(*keys) = page.driver.browser.action.send_keys(*keys).perform
  def focused = page.evaluate_script("document.activeElement.innerText")

  # WCAG 2.2 AA, and axe's own advice. Only the colors are different in the dark.
  def expect_accessible(path = nil)
    visit path if path
    expect(page).to have_css("h1")
    device_is "light"
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa, :wcag22aa, :"best-practice")
    device_is "dark"
    expect(page).to be_axe_clean.checking_only(:"color-contrast")
  end

  def refuse(button)
    page.execute_script("document.querySelectorAll('form').forEach((form) => form.noValidate = true)")
    click_button button, match: :first
    expect(page).to have_css("#error_explanation")
  end

  def open_box
    page.execute_script(<<~JS)
      const node = document.createTreeWalker(document.querySelector("article"), NodeFilter.SHOW_TEXT).nextNode()
      const range = document.createRange()
      range.setStart(node, 4)
      range.setEnd(node, 8)
      getSelection().removeAllRanges()
      getSelection().addRange(range)
    JS
    expect(page).to have_css("[role=dialog] li")
  end

  def choose_words
    page.execute_script("document.querySelector('[data-passage-target=passages] li:last-child button').focus()")
    press :tab
    2.times { press :arrow_right }
    expect(page).to have_text("Arrow keys choose words.")
  end

  def comment_with_a_vote
    comment = opening.comments.create!(readership: nil, body: "Wait and see", start_offset: 4, end_offset: 8)
    comment.votes.create!(readership: readerships(:reader), agree: true)
    opening.comments.create!(readership: readerships(:reader), body: "Why twice?", start_offset: 4, end_offset: 8)
  end

  describe "axe finds nothing wrong with" do
    it "the pages for people who aren't signed in" do
      invitation = novel.invitations.create!(email_address: "new@example.com")
      users(:four).update_columns(unconfirmed_email_address: "f@example.com")

      expect_accessible new_session_path
      expect_accessible new_password_path
      expect_accessible edit_password_path(users(:one).password_reset_token)
      expect_accessible new_registration_path
      refuse "Sign up"
      expect_accessible
      expect_accessible privacy_policy_path
      expect_accessible new_ticket_path
      refuse "Send"
      expect_accessible
      expect_accessible invitation_path(invitation.generate_token_for(:acceptance))
      expect_accessible invitation_path("nope")
      expect_accessible email_confirmation_path(users(:four).generate_token_for(:email_confirmation))
      expect_accessible email_confirmation_path("nope")
      users(:four).update!(email_address_confirmed_at: nil)
      expect_accessible registration_confirmation_path(users(:four).generate_token_for(:registration_confirmation))
      expect_accessible registration_confirmation_path("nope")
      expect_accessible unsubscribe_path(readerships(:reader).generate_token_for(:unsubscribe))
      expect_accessible unsubscribe_path("nope")
    end

    it "a writer's pages" do
      novel.invitations.create!(email_address: "new@example.com")
      posting = Posting.create!(chapter: opening, title: "A first look", show_pen_name: true)
      drafts(:first).update!(notes: "Two chapters.")
      comment_with_a_vote

      sign_in users(:one)
      expect_accessible root_path
      find(".book", match: :first).hover
      expect(page).to have_css(".book[data-open]")
      expect_accessible
      expect_accessible project_path(novel)
      expect_accessible new_project_path
      refuse "Save project"
      expect_accessible
      expect_accessible edit_project_path(novel)
      expect_accessible notifications_path
      expect_accessible project_draft_comments_path(novel, 1)
      expect_accessible project_draft_path(novel, 1)
      find_field("viewable_#{chapters(:storm).id}").check
      click_button "Save"
      expect(page).to have_button("Notify readers")
      expect_accessible
      expect_accessible edit_project_draft_path(novel, 1)
      drafts(:second).add_chapters([ { title: "The Letter", body_html: "<p>The lamp had gone out.</p>" }, { title: "The Harbour", body_html: "<p>Nobody came.</p>" } ])
      expect_accessible project_draft_path(novel, 2)
      expect_accessible project_draft_chapter_path(novel, 2, 1)
      expect_accessible new_project_draft_chapter_posting_path(novel, 1, 2)
      expect_accessible edit_project_draft_chapter_posting_path(novel, 1, 1)
      expect_accessible project_draft_chapter_path(novel, 1, 1)
      open_box
      expect_accessible
      expect_accessible postings_path
      expect_accessible posting_path(posting)
      expect_accessible series_path(series(:saga))
      expect_accessible new_series_path
      expect_accessible edit_series_path(series(:saga))
      expect_accessible profile_path
      find("header summary").click
      expect_accessible
      expect_accessible edit_profile_path
      expect_accessible new_project_draft_path(novel)
      refuse "Save as a new draft"
      expect_accessible
      expect_accessible new_project_upload_path(novel)
      attach_file "Your file", file_fixture("manuscript.docx")
      expect(page).to have_select("What are you uploading?")
      expect_accessible
      expect_accessible project_upload_path(novel, upload("waiting"))
      expect_accessible project_upload_path(novel, upload("failed", failure: "unreadable"))
      versions = [ ScrivenerProject::Version.new(id: "1:0", snapshot: "First Draft", scenes: 3), ScrivenerProject::Version.new(id: "1:current", snapshot: nil, scenes: nil) ]
      folders = [ ScrivenerProject::Folder.new(title: "Manuscript", everything: true, versions:) ]
      allow_any_instance_of(Upload).to receive(:folders).and_return(folders)
      expect_accessible project_upload_path(novel, upload("choosing"))
    end

    it "a reader's pages" do
      comment_with_a_vote
      posting = Posting.create!(chapter: opening)
      invitation = projects(:sequel).invitations.create!(email_address: users(:two).email_address)
      readerships(:reader).notifications.create!(draft: drafts(:first), new_draft: true)
      request = users(:two).access_requests.create!(support_user: users(:support))

      sign_in users(:two)
      expect_accessible root_path
      request.allow!
      expect_accessible root_path
      expect_accessible project_path(novel)
      expect_accessible project_draft_path(novel, 1)
      expect_accessible project_draft_chapter_path(novel, 1, 1)
      # Axe opens a tab of its own, which would end full screen and close this. On an iPhone it only fills the window.
      page.execute_script("document.documentElement.requestFullscreen = undefined")
      click_button "Full screen"
      expect(page).to have_css("dialog")
      expect_accessible
      find("dialog [aria-label=Close]").click
      expect(page).to have_no_css("dialog")
      open_box
      find("[role=dialog] time", match: :first).hover
      expect(page).to have_css("[role=tooltip]")
      expect_accessible
      find("[role=dialog] summary", text: "Edit").click
      expect(page).to have_css("[role=dialog] li textarea:focus")
      expect_accessible
      12.times { opening.comments.create!(readership: readerships(:reader), body: "And again", start_offset: 4, end_offset: 8) }
      visit current_path
      choose_words
      expect_accessible
      press :enter
      expect(page).to have_css("[role=dialog] textarea:focus")
      expect_accessible
      expect_accessible posting_path(posting)
      expect_accessible notifications_path
      expect_accessible invitation_path(invitation.generate_token_for(:acceptance))
      visit project_path(novel)
      expect(page).to have_css("turbo-cable-stream-source[channel='Turbo::StreamsChannel'][connected]", visible: :all, count: 2)
      readerships(:reader).broadcast_removal
      expect(page).to have_css("[role=alert] h1", text: "You no longer have access to The Lighthouse.")
      expect_accessible
    end

    it "support's pages" do
      comment_with_a_vote
      Kaminari.config.default_per_page.succ.times { |number| Ticket.create!(body: "Problem #{number}", email_address: "someone@example.com") }
      ticket = Ticket.create!(body: "It broke", user: users(:one))

      sign_in users(:support)
      expect_accessible new_authenticator_path
      users(:support).sessions.last.touch(:second_step_at)
      expect_accessible support_tickets_path
      expect_accessible support_ticket_path(ticket)
      expect_accessible support_users_path
      expect_accessible support_user_path(users(:one))
      users(:one).access_requests.create!(support_user: users(:support)).allow!
      expect_accessible support_user_path(users(:one))
      expect_accessible support_user_project_path(users(:one), novel)
      expect_accessible support_user_project_draft_path(users(:one), novel, 1)
      expect_accessible support_user_project_draft_chapter_path(users(:one), novel, 1, 1)
    end

    it "reporting a comment, and the moderators' pages" do
      comment = comment_with_a_vote
      sign_in users(:one)
      report_path = new_project_draft_chapter_comment_report_path(novel, 1, 1, comment)
      expect_accessible report_path
      click_button "Report"
      expect(page).to have_text("You've reported this comment.")
      expect_accessible

      Capybara.reset_sessions!
      users(:moderator).update!(otp_secret: ROTP::Base32.random)
      sign_in users(:moderator)
      expect_accessible new_second_step_path
      users(:moderator).sessions.last.touch(:second_step_at)
      expect_accessible moderation_reported_comments_path
      expect_accessible moderation_reported_comment_path(ReportedComment.sole)
      click_button "Find out who this is"
      expect(page).to have_text("Ben Two")
      expect_accessible
      click_link "Ban from this project"
      expect(page).to have_css("h1", text: "Ban Quiet Heron")
      expect_accessible
      refuse "Ban Quiet Heron"
      expect_accessible
      ban = readerships(:reader).bans.create!(reason: "Rude", reported_comment: ReportedComment.sole)
      ban.send_appeal("Sorry")
      app_ban_path = new_moderation_reported_comment_app_ban_path(ReportedComment.sole)
      expect_accessible app_ban_path
      app_ban = Ban.create!(user: users(:one), reason: "Rude", reported_comment: ReportedComment.for(opening.comments.create!(body: "Rubbish", start_offset: 4, end_offset: 8)))
      expect_accessible moderation_ban_path(app_ban)
      expect_accessible appeal_path(app_ban.generate_token_for(:appeal))
      expect_accessible moderation_bans_path
      expect_accessible moderation_ban_path(ban)
    end

    it "banning someone, and appealing" do
      sign_in users(:one)
      expect_accessible new_project_readership_ban_path(novel, readerships(:reader))
      refuse "Ban Quiet Heron"
      expect_accessible
      ban = readerships(:reader).bans.create!(reason: "Rude")
      appeal = appeal_path(ban.generate_token_for(:appeal))
      expect_accessible appeal
      refuse "Send appeal"
      expect_accessible
      ban.reload.send_appeal("Sorry")
      expect_accessible appeal
      expect_accessible appeal_path("nope")
      expect_accessible project_ban_path(novel, ban)
      expect_accessible project_path(novel)
      expect_accessible notifications_path
    end
  end

  def upload(status, **fields)
    Upload.insert!({ project_id: novel.id, status:, file_type: "scrivener", created_at: Time.current, updated_at: Time.current }.merge(fields))
    Upload.order(:id).last
  end

  it "starts with a link past the header" do
    sign_in users(:one)
    visit project_path(novel)
    press :tab
    expect(focused).to eq("Skip to content")
    press :enter
    expect(page).to have_css("main:focus")
    press :tab
    # The first link in the page itself.
    expect(focused).to eq("The Salt Road")
  end

  it "puts the keyboard on the reasons a form was refused" do
    visit new_registration_path
    refuse "Sign up"
    expect(page).to have_css("#error_explanation:focus")
  end

  it "keeps the same page while an upload is converted, so the keyboard and a screen reader stay where they are" do
    converting = upload("waiting")
    sign_in users(:one)
    visit project_upload_path(novel, converting)
    page.execute_script("document.querySelector('[role=status]').kept = true; document.querySelector('main a').focus()")

    converting.update_columns(status: "converting")
    expect(page).to have_text("Converting…", wait: 5)
    expect(page.evaluate_script("document.querySelector('[role=status]').kept")).to be(true)
    expect(focused).to eq("The Lighthouse")

    # It has to have kept going after the first time.
    converting.update_columns(status: "failed", failure: "unreadable")
    expect(page).to have_css("[role=alert]", wait: 5)
  end
end
