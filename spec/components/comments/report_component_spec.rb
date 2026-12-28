require "rails_helper"

RSpec.describe Comments::ReportComponent, type: :component do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:comment) { chapters(:opening).comments.create!(readership: readerships(:reader), body: "Why twice?", start_offset: 4, end_offset: 8) }

  def links(**) = render_inline(described_class.new(comment:, **)).css("a").map(&:text)

  it "lets everyone report it, and the writer ban the reader who made it" do
    expect(links(for_writer: false)).to eq([ "Report" ])
    expect(links(for_writer: true)).to eq([ "Report", "Ban" ])
  end
end
