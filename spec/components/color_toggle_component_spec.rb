require "rails_helper"

RSpec.describe ColorToggleComponent, type: :component do
  it "has a button for each, and says what's saved now, so the stylesheet can show the right one" do
    render_inline(described_class.new(user: User.new(color_scheme: "dark")))
    expect(page).to have_css(".color-toggle[data-scheme=dark]")
    sent = page.all("form").to_h { |form| [ form.find("button").text, form.find("[name='user[color_scheme]']", visible: :all).value ] }
    expect(sent).to eq("Dark mode" => "dark", "Light mode" => "light")
  end
end
