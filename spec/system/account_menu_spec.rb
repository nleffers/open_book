require "rails_helper"

RSpec.describe "The menu in the header", type: :system do
  fixtures :users

  let(:menu_button) { find("header summary", text: "Ben Two") }

  before do
    visit new_session_path
    fill_in "email_address", with: "two@example.com"
    fill_in "password", with: "plum-harbour-kettle-8317"
    click_button "Sign in"
    expect(page).to have_css("header summary", text: "Ben Two")
  end

  it "opens from its button, and closes from it, from outside, or with Escape" do
    expect(page).to have_no_button("Sign out")
    menu_button.click
    expect(page).to have_link("Profile").and have_button("Sign out")
    menu_button.click
    expect(page).to have_no_button("Sign out")

    menu_button.click
    expect(page).to have_button("Sign out")
    find("main").click
    expect(page).to have_no_button("Sign out")

    menu_button.click
    expect(page).to have_button("Sign out")
    page.send_keys :escape
    expect(page).to have_no_button("Sign out")
    expect(page.evaluate_script("document.activeElement.tagName")).to eq("SUMMARY")
  end

  it "leads to the profile, and is closed after going back" do
    menu_button.click
    click_on "Profile"
    expect(page).to have_css("h1", text: "Profile")
    uncheck "Email me"
    click_on "Save"
    expect(page).to have_text("Saved your notification settings.")
    expect(page).to have_unchecked_field("Email me").and have_checked_field("Notify me in the app")

    click_on "Open Book"
    expect(page).to have_no_css("h1", text: "Profile")
    menu_button.click
    click_on "Profile"
    expect(page).to have_css("h1", text: "Profile")
    page.go_back
    expect(page).to have_no_css("h1", text: "Profile")
    expect(page).to have_no_button("Sign out")
  end

  it "signs out" do
    menu_button.click
    click_on "Sign out"
    expect(page).to have_button("Sign in")
  end
end
