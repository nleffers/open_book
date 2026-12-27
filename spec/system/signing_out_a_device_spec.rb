require "rails_helper"

RSpec.describe "Signing out another device", type: :system do
  include ActiveJob::TestHelper

  fixtures :users

  def sign_in_as(user)
    visit new_session_path
    fill_in "email_address", with: user.email_address
    fill_in "password", with: "plum-harbour-kettle-8317"
    click_button "Sign in"
    expect(page).to have_css("header summary", text: user.name)
    expect(page).to have_css("turbo-cable-stream-source[connected]", visible: :all)
  end

  it "stops the live updates of pages open there, while this one gets its own back" do
    Capybara.using_session(:phone) { sign_in_as users(:one) }
    sign_in_as users(:one)
    visit profile_path
    perform_enqueued_jobs do
      within("main") { click_button "Sign out" }
      expect(page).to have_text("Signed out that device.")
    end
    within("main") { expect(page).to have_no_button("Sign out") }

    # A dropped connection comes back after a few seconds.
    Capybara.using_session(:phone) { expect(page).to have_css("turbo-cable-stream-source:not([connected])", visible: :all, wait: 5) }
    expect(page).to have_css("turbo-cable-stream-source[connected]", visible: :all, wait: 20)
    sleep 1
    Turbo::StreamsChannel.broadcast_update_to users(:one), :notifications, targets: "h1", html: "Live"
    expect(page).to have_css("h1", text: "Live")
    Capybara.using_session(:phone) do
      expect(page).to have_no_css("h1", text: "Live")
      visit root_path
      expect(page).to have_current_path(new_session_path)
    end
  end
end
