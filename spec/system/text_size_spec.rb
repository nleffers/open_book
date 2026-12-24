require "rails_helper"

RSpec.describe "Text size", type: :system do
  fixtures :users, :series, :projects

  let(:user) { users(:two) }

  before do
    visit new_session_path
    fill_in "email_address", with: user.email_address
    fill_in "password", with: "plum-harbour-kettle-8317"
    click_button "Sign in"
    find("header summary").click
  end

  def press(name) = find("header button[aria-label=#{name}]").click

  # The browser's own size is 16px.
  def have_text_of(size) = have_css("main", style: { "font-size" => size })
  def have_chosen(name) = have_css("header button[aria-pressed=true]", count: 1).and(have_css("header button[aria-label=#{name}][aria-pressed=true]"))
  def have_saved(size) = satisfy { page.document.synchronize { user.reload.text_size == size or raise Capybara::ExpectationNotMet } }

  it "changes at once and saves it, without losing what's on the page" do
    visit new_project_path
    fill_in "Title", with: "Half written"
    find("header summary").click
    expect(page).to have_text_of("16px").and have_chosen("Normal")

    press "Large"
    expect(page).to have_text_of("20px").and have_chosen("Large")
    expect(page).to have_field("Title", with: "Half written")
    expect(page).to have_saved("large")

    press "Small"
    expect(page).to have_text_of("14px").and have_chosen("Small")
    expect(page).to have_saved("small")

    visit profile_path
    expect(page).to have_text_of("14px")
  end

  it "changes the books on the shelf at once too, without their animation" do
    expect(page).to have_css(".book-jacket")
    width = page.evaluate_script(<<~JS)
      (() => {
        document.querySelector("header button[aria-label=Large]").click()
        return getComputedStyle(document.querySelector(".book-jacket")).width
      })()
    JS
    expect(width).to eq("70px")
  end

  it "saves the last one pressed" do
    [ "Large", "Small", "Normal", "Large" ].each { |name| press name }
    expect(page).to have_text_of("20px")
    expect(page).to have_saved("large")
  end

  it "keeps the new size when someone goes back, and is normal again once they sign out" do
    click_on "Open Mic"
    expect(page).to have_css("h1", text: "Open Mic")
    find("header summary").click
    press "Large"
    expect(page).to have_saved("large")
    page.go_back
    expect(page).to have_css("h1", text: "Your projects")
    expect(page).to have_text_of("20px")

    find("header summary").click
    click_button "Sign out"
    expect(page).to have_button("Sign in")
    expect(page).to have_text_of("16px")
  end

  it "keeps the menu on the screen on a phone, so the size can be changed back" do
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 800, deviceScaleFactor: 1, mobile: false)
    press "Large"
    expect(page).to have_text_of("20px")
    expect(page.evaluate_script("document.querySelector('header details > div').getBoundingClientRect().left")).to be >= 0
  ensure
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
  end

  it "changes back if it couldn't be saved" do
    user.sessions.destroy_all
    press "Large"
    expect(page).to have_text_of("16px").and have_chosen("Normal")
    expect(user.reload.text_size).to eq("normal")
  end
end
