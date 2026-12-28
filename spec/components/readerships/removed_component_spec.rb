require "rails_helper"

RSpec.describe Readerships::RemovedComponent, type: :component do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  it "names the project, as an alert" do
    render_inline(described_class.new(readership: readerships(:reader)))
    expect(page).to have_css("[role=alert]", text: "You no longer have access to The Lighthouse.")
    expect(page).to have_link("Home", href: "/")
  end
end
