require "rails_helper"

RSpec.describe Comments::VotesComponent, type: :component do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:comment) { chapters(:opening).comments.create!(readership: nil, body: "Wait and see", start_offset: 4, end_offset: 8) }

  it "is nothing while there are none" do
    expect(render_inline(described_class.new(comment:)).to_html).to be_blank
  end

  it "counts each side" do
    comment.votes.create!(readership: readerships(:reader), agree: false)
    render_inline(described_class.new(comment:))
    expect(page.all("p").map { _1.text.squish }).to eq([ "1 disagree: Quiet Heron (two@example.com)" ])
  end

  it "names an Open Mic reader by pseudonym only to the writer, even once their account is gone, and in full to support" do
    invited = readerships(:reader)
    open_mic = Posting.create!(chapter: chapters(:opening)).readership_for(users(:four))
    [ invited, open_mic ].each { |readership| comment.votes.create!(readership:, agree: true) }
    names = ->(for_support) { render_inline(described_class.new(comment: Comment.find(comment.id), for_support:)).text.squish.delete_prefix("2 agree: ") }

    expect(names.(false)).to eq("Quiet Heron (two@example.com), #{open_mic.pseudonym}")
    expect(names.(true)).to eq("Quiet Heron (two@example.com), #{open_mic.pseudonym} (four@example.com)")

    [ users(:two), users(:four) ].each(&:destroy!)
    expect(names.(false)).to eq("Quiet Heron, #{open_mic.pseudonym}")
    expect(names.(true)).to eq("Quiet Heron (a deleted account), #{open_mic.pseudonym} (a deleted account)")
  end
end
