require "rails_helper"

RSpec.describe TextSizeComponent, type: :component do
  it "has three sizes, with the saved one pressed" do
    render_inline(described_class.new(user: User.new(text_size: "large")))
    expect(page.all("button").to_h { [ _1["aria-label"], _1["aria-pressed"] ] }).to eq("Small" => "false", "Normal" => "false", "Large" => "true")
  end
end
