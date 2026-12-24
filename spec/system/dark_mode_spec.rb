require "rails_helper"

RSpec.describe "Dark mode", type: :system do
  fixtures :users, :series, :projects

  LIGHT = "rgba(231, 223, 213, 1)"
  DARK = "rgba(33, 28, 23, 1)"

  def device_is(scheme)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-color-scheme", value: scheme } ])
  end

  def have_background(color) = have_css("body", style: { "background-color" => color })

  after { device_is "" }

  it "follows the device, until someone chooses in their profile" do
    device_is "dark"
    visit new_session_path
    expect(page).to have_background(DARK)
    device_is "light"
    expect(page).to have_background(LIGHT)

    fill_in "email_address", with: users(:two).email_address
    fill_in "password", with: "plum-harbour-kettle-8317"
    click_button "Sign in"
    expect(page).to have_css("header summary")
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
end
