require "rails_helper"

RSpec.describe Comments::VoteComponent, type: :component do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:comment) { chapters(:opening).comments.create!(readership: nil, body: "Wait and see", start_offset: 4, end_offset: 8) }

  # Each button's label, whether it's pressed, and what pressing it does.
  def buttons
    page.all("form").map { |form| [ form.find("button").text, form.find("button")["aria-pressed"], form.find("[name=_method]", visible: :all).value ] }
  end

  it "has neither pressed before they vote" do
    render_inline(described_class.new(comment:, vote: nil))
    expect(buttons).to eq([ [ "Agree", "false", "patch" ], [ "Disagree", "false", "patch" ] ])
  end

  it "has their vote pressed, and pressing it again takes it back" do
    render_inline(described_class.new(comment:, vote: Vote.new(agree: false)))
    expect(buttons).to eq([ [ "Agree", "false", "patch" ], [ "Disagree", "true", "delete" ] ])
  end
end
