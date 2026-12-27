require "rails_helper"

RSpec.describe CommentsHelper, type: :helper do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:comment) { chapters(:opening).comments.create!(body: "Wait and see", start_offset: 4, end_offset: 8) }

  it "names an Open Mic reader's vote by pseudonym only to the writer, even once their account is gone, and in full to support" do
    invited = readerships(:reader)
    open_mic = Posting.create!(chapter: chapters(:opening)).readership_for(users(:four))
    votes = [ invited, open_mic ].map { |readership| comment.votes.create!(readership:, agree: true) }
    names = ->(for_support) { helper.voter_names(votes.each(&:reload), for_support:) }

    expect(names.(false)).to eq("Quiet Heron (two@example.com), #{open_mic.pseudonym}")
    expect(names.(true)).to eq("Quiet Heron (two@example.com), #{open_mic.pseudonym} (four@example.com)")

    [ users(:two), users(:four) ].each(&:destroy!)
    expect(names.(false)).to eq("Quiet Heron, #{open_mic.pseudonym}")
    expect(names.(true)).to eq("Quiet Heron (a deleted account), #{open_mic.pseudonym} (a deleted account)")
  end

  it "sends everything about a comment on Open Mic to its posting, so nobody ends up at the private chapter" do
    posting = Posting.create!(chapter: chapters(:opening))
    paths = [ helper.comments_path_for(comment.chapter, posting), *%i[ comment_path_for vote_path_for report_path_for comment_page_path_for ].map { helper.public_send(_1, comment, posting) } ]
    expect(paths).to all(start_with("/open_mic/#{posting.id}"))
  end
end
