require "rails_helper"

RSpec.describe "Notifying readers", type: :system do
  include ActiveJob::TestHelper

  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  # The bell's count arrives through a broadcast job, so jobs run as soon as they're queued.
  around { |example| perform_enqueued_jobs { example.run } }

  let(:novel) { projects(:novel) }

  def sign_in_as(user)
    visit new_session_path
    fill_in "email_address", with: user.email_address
    fill_in "password", with: "plum-harbour-kettle-8317"
    click_button "Sign in"
    expect(page).to have_css("header summary", text: user.name)
  end

  # The bell is an icon, so it's found by its label.
  def have_bell(label) = have_css("#notification_bell[aria-label='#{label}']")

  it "offers the writer to tell readers about new chapters, and the reader's bell shows it live" do
    sign_in_as users(:two)
    visit project_path(novel)
    expect(page).to have_bell("Notifications")

    Capybara.using_session(:writer) do
      sign_in_as users(:one)
      visit project_draft_path(novel, 1)
      check "viewable_#{chapters(:storm).id}"
      click_on "Save"
      expect(page).to have_text("Readers can see more of this draft now.")
      click_on "Notify readers"
      expect(page).to have_text("Notified 1 reader.")
    end

    expect(page).to have_bell("Notifications, 1 unread")
    find("#notification_bell").click
    expect(page).to have_text("New chapters in The Lighthouse, draft 1")
    click_on "New chapters in The Lighthouse, draft 1"

    expect(page).to have_current_path(project_draft_path(novel, 1))
    expect(page).to have_link("The Storm")
    expect(page).to have_bell("Notifications")
    expect(ActionMailer::Base.deliveries.map(&:subject)).to eq([ "New chapters in The Lighthouse, draft 1" ])
  end

  it "shows an invite in the bell live, and takes it out again when it's cancelled" do
    sign_in_as users(:four)
    expect(page).to have_bell("Notifications")

    Capybara.using_session(:writer) do
      sign_in_as users(:one)
      visit project_path(novel)
      fill_in "Invite a reader by email address", with: "four@example.com"
      click_on "Send invite"
      expect(page).to have_text("Invite sent to four@example.com.")
    end
    expect(page).to have_bell("Notifications, 1 unread")

    Capybara.using_session(:writer) { click_on "Cancel" }
    expect(page).to have_bell("Notifications")

    novel.invitations.create!(email_address: "four@example.com")
    expect(page).to have_bell("Notifications, 1 unread")
    find("#notification_bell").click
    expect(page).to have_text("Ada One invited you to read The Lighthouse")
    click_on "Accept"
    expect(page).to have_css("h1", text: "The Lighthouse").and have_bell("Notifications")
  end

  it "opens an up-to-date list, even if the pointer was on the bell before the invite came" do
    sign_in_as users(:four)
    find("#notification_bell").hover
    sleep 0.5 # Turbo would load the page after 0.1 seconds, and keep it for 10.
    novel.invitations.create!(email_address: "four@example.com")
    expect(page).to have_bell("Notifications, 1 unread")
    find("#notification_bell").click
    expect(page).to have_text("Ada One invited you to read The Lighthouse")
  end
end
