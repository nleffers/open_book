require "rails_helper"

RSpec.describe Chapters::ProtectedComponent, type: :component do
  it "puts what it's given inside the copy guard, and a note in its place when it's printed" do
    render_inline(described_class.new(unit: "scene")) { "The lamp went out." }
    expect(page).to have_css("[data-controller=no-copy]", text: "The lamp went out.")
    expect(page).to have_text("This scene can't be printed.")
  end
end
