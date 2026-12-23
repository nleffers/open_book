require "rails_helper"

RSpec.describe "Leaving a project", type: :system do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  it "asks first, then takes the project off the reader's list" do
    visit new_session_path
    fill_in "email_address", with: "two@example.com"
    fill_in "password", with: "plum-harbour-kettle-8317"
    click_button "Sign in"
    click_on "The Lighthouse"
    dismiss_confirm(/Leave The Lighthouse\?/) { click_button "Leave project" }
    expect(page).to have_css("h1", text: "The Lighthouse")

    accept_confirm { click_button "Leave project" }
    expect(page).to have_text("You've left The Lighthouse.").and have_no_link("The Lighthouse")
  end
end
