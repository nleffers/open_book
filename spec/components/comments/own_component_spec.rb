require "rails_helper"

RSpec.describe Comments::OwnComponent, type: :component do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:comment) { chapters(:opening).comments.create!(readership: nil, body: "Wait and see", start_offset: 4, end_offset: 8) }

  it "is closed, with the comment's text in the form" do
    render_inline(described_class.new(comment:))
    expect(page).to have_css("details:not([open])")
    expect(page.find("textarea", visible: :all).value.strip).to eq("Wait and see")
    expect(page).to have_button("Delete")
  end

  it "stays open, saying what's wrong, when a change is refused" do
    comment.update(body: "")
    render_inline(described_class.new(comment:))
    expect(page).to have_css("details[open] [role=alert]", text: "Body can't be blank")
  end
end
