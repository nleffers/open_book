require "rails_helper"

RSpec.describe "Removing a reader", type: :system do
  include ActiveJob::TestHelper

  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }

  def sign_in_as(user)
    visit new_session_path
    fill_in "email_address", with: user.email_address
    fill_in "password", with: "plum-harbour-kettle-8317"
    click_button "Sign in"
    expect(page).to have_css("header summary", text: user.name)
  end

  # Every live connection on the page is up, so nothing sent to it is missed.
  def expect_live
    expect(page).to have_css("main turbo-cable-stream-source[connected]", visible: :all)
    expect(page).to have_no_css("turbo-cable-stream-source:not([connected])", visible: :all)
  end

  it "takes them off the project, draft and chapter they have open, and Back doesn't bring them back" do
    sign_in_as users(:two)
    chapter_tab = current_window
    others = [ project_path(novel), project_draft_path(novel, 1) ].map do |path|
      open_new_window.tap { |tab| within_window(tab) { visit(path) && expect_live } }
    end
    click_on "The Lighthouse"
    click_on "Draft 1"
    click_on "1. The Letter"
    expect(page).to have_text("The lamp had gone out")
    expect_live

    Capybara.using_session(:writer) do
      sign_in_as users(:one)
      visit project_path(novel)
      click_on "Remove", match: :first
      expect(page).to have_text("Removed two@example.com.")
    end

    [ chapter_tab, *others ].each do |tab|
      within_window(tab) do
        expect(page).to have_text("You no longer have access to The Lighthouse.")
        expect(page).to have_css("header summary", text: users(:two).name)
        expect(page).to have_no_text("The lamp had gone out")
        expect(page).to have_no_text("Draft 1")
        expect(page).to have_no_css("main turbo-cable-stream-source", visible: :all)
      end
    end

    page.go_back
    expect(page).to have_no_text("You no longer have access")
    expect(page).to have_no_link("1. The Letter")

    visit root_path
    expect(page).to have_no_link("The Lighthouse")
  end

  it "signs someone out of every page when they're banned from the app, and takes readers off a banned writer's pages" do
    posting = Posting.create!(chapter: chapters(:opening))
    sign_in_as users(:one)
    visit project_draft_chapter_path(novel, 1, 1)
    expect_live
    { two: project_draft_chapter_path(novel, 1, 1), four: posting_path(posting) }.each do |name, path|
      Capybara.using_session(name) do
        sign_in_as users(name)
        visit path
        expect_live
      end
    end

    comment = chapters(:opening).comments.create!(body: "Rubbish", start_offset: 4, end_offset: 8)
    perform_enqueued_jobs(except: DisconnectJob) { Ban.create!(user: users(:one), reason: "Rude", reported_comment: ReportedComment.for(comment)) }

    expect(page).to have_text("You've been banned from Open Book, and signed out.")
    expect(page).to have_no_text("The lamp had gone out")
    perform_enqueued_jobs(only: DisconnectJob)
    expect(page).to have_no_css("turbo-cable-stream-source[connected]", visible: :all)
    visit root_path
    expect(page).to have_current_path(new_session_path)
    [ :two, :four ].each do |name|
      Capybara.using_session(name) do
        expect(page).to have_text("You no longer have access to The Lighthouse.")
        expect(page).to have_no_text("The lamp had gone out")
      end
    end
  end

  it "leaves them on an Open Mic page, but a ban takes them off it, and they can appeal" do
    posting = Posting.create!(chapter: chapters(:opening))
    comment = chapters(:opening).comments.create!(readership: readerships(:reader), body: "Rubbish", start_offset: 4, end_offset: 8)
    sign_in_as users(:two)
    visit posting_path(posting)
    expect_live
    readerships(:reader).broadcast_removal
    expect(page).to have_text("The lamp had gone out")

    Capybara.using_session(:writer) do
      sign_in_as users(:one)
      visit project_draft_chapter_path(novel, 1, 1, anchor: "comment_#{comment.id}")
      find("[role=dialog]").click_link("Ban")
      fill_in "Why are you banning them?", with: "Rude"
      click_button "Ban Quiet Heron"
      expect(page).to have_text("Banned Quiet Heron.")
      expect(page).to have_css("#notification_bell[aria-label='Notifications']")
      expect(page).to have_no_css("turbo-cable-stream-source:not([connected])", visible: :all)
    end

    expect(page).to have_text("You no longer have access to The Lighthouse.")
    expect(page).to have_no_text("The lamp had gone out")
    visit postings_path
    expect(page).to have_no_text("The Lighthouse")

    perform_enqueued_jobs do
      visit appeal_path(Ban.sole.generate_token_for(:appeal))
      fill_in "Why should the ban be lifted?", with: "Sorry"
      click_button "Send appeal"
      expect(page).to have_text("Your appeal has gone to its writer.")
    end
    Capybara.using_session(:writer) { expect(page).to have_css("#notification_bell[aria-label='Notifications, 1 unread']") }
  end
end
