require "rails_helper"

RSpec.describe "Dark mode", type: :system do
  fixtures :users, :series, :projects

  LIGHT = "rgba(231, 223, 213, 1)"
  DARK = "rgba(33, 28, 23, 1)"

  def device_is(scheme)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-color-scheme", value: scheme } ])
  end

  def have_background(color) = have_css("body", style: { "background-color" => color })

  def sign_in
    visit new_session_path
    fill_in "email_address", with: users(:two).email_address
    fill_in "password", with: "plum-harbour-kettle-8317"
    click_button "Sign in"
    expect(page).to have_css("header summary")
  end

  after { device_is "" }

  it "follows the device, until someone chooses in their profile" do
    device_is "dark"
    visit new_session_path
    expect(page).to have_background(DARK)
    device_is "light"
    expect(page).to have_background(LIGHT)

    sign_in
    visit profile_path

    # Without a reload.
    choose "Dark"
    click_button "Save colors"
    expect(page).to have_text("Saved your profile.")
    expect(page).to have_background(DARK)

    device_is "dark"
    choose "Light"
    click_button "Save colors"
    expect(page).to have_background(LIGHT)
  end

  describe "the toggle in the header's menu" do
    let(:user) { users(:two) }

    before do
      device_is "light"
      sign_in
    end

    def have_saved(scheme) = satisfy { page.document.synchronize { user.reload.color_scheme == scheme or raise Capybara::ExpectationNotMet } }

    it "switches at once and saves it, without losing what's on the page" do
      visit new_project_path
      fill_in "Title", with: "Half written"
      find("header summary").click
      expect(page).to have_no_button("Light mode")
      click_button "Dark mode"
      expect(page).to have_background(DARK)
      expect(page).to have_field("Title", with: "Half written")
      expect(page).to have_button("Light mode", focused: true).and have_no_button("Dark mode")
      expect(page).to have_saved("dark")

      visit profile_path
      expect(page).to have_background(DARK)
      find("header summary").click
      click_button "Light mode"
      expect(page).to have_background(LIGHT)
      expect(page).to have_checked_field("Light")
      expect(page).to have_saved("light")
    end

    it "offers light first when the device is dark" do
      device_is "dark"
      find("header summary").click
      expect(page).to have_button("Light mode").and have_no_button("Dark mode")
    end

    it "keeps the new colors when someone goes back" do
      click_on "Open Mic"
      expect(page).to have_css("h1", text: "Open Mic")
      find("header summary").click
      click_button "Dark mode"
      expect(page).to have_saved("dark")
      page.go_back
      expect(page).to have_css("h1", text: "Your projects")
      expect(page).to have_background(DARK)
    end

    it "switches back if it couldn't be saved" do
      user.sessions.destroy_all
      find("header summary").click
      click_button "Dark mode"
      expect(page).to have_background(LIGHT)
      expect(page).to have_button("Dark mode")
      expect(user.reload.color_scheme).to eq("light dark")
    end
  end
end
