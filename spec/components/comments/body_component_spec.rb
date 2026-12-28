require "rails_helper"

RSpec.describe Comments::BodyComponent, type: :component do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:comment) { chapters(:opening).comments.create!(readership: nil, body: "Wait and see", start_offset: 4, end_offset: 8) }

  it "shows the text as it was typed, never as HTML" do
    comment.body = "Two\nlines <b>here</b>"
    render_inline(described_class.new(comment:))
    expect(page.find("p").native.text).to eq("Two\nlines <b>here</b>")
  end

  it "says when it's been edited" do
    render_inline(described_class.new(comment:))
    expect(page).to have_no_text("(edited)")

    comment.update!(body: "Changed", updated_at: 1.minute.from_now)
    render_inline(described_class.new(comment:))
    expect(page).to have_text("(edited)")
  end
end
