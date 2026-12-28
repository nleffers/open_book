require "rails_helper"

RSpec.describe Comments::CommenterComponent, type: :component do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:comment) { chapters(:opening).comments.create!(readership: readerships(:reader), body: "Why twice?", start_offset: 4, end_offset: 8) }

  def shown(for_writer:) = render_inline(described_class.new(comment:, for_writer:)).text.squish

  it "is a pseudonym, with an email address for the writer only" do
    expect(shown(for_writer: true)).to eq("Quiet Heron (two@example.com)")
    expect(shown(for_writer: false)).to eq("Quiet Heron")
  end

  it "is only a pseudonym to the writer too, for a reader from Open Mic or one whose account is gone" do
    comment.readership.open_mic = true
    expect(shown(for_writer: true)).to eq("Quiet Heron")

    comment.readership.assign_attributes(open_mic: false, user: nil)
    expect(shown(for_writer: true)).to eq("Quiet Heron")
  end

  it "is the author, for the writer's own" do
    comment.readership = nil
    expect([ true, false ].map { shown(for_writer: _1) }).to all(eq("Author"))
  end
end
