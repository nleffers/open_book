require "rails_helper"

RSpec.describe CommentsHelper, type: :helper do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:comment) { chapters(:opening).comments.create!(body: "Wait and see", start_offset: 4, end_offset: 8) }

  it "sends everything about a comment on Open Mic to its posting, so nobody ends up at the private chapter" do
    posting = Posting.create!(chapter: chapters(:opening))
    paths = [ helper.comments_path_for(comment.chapter, posting), *%i[ comment_path_for vote_path_for report_path_for comment_page_path_for ].map { helper.public_send(_1, comment, posting) } ]
    expect(paths).to all(start_with("/open_mic/#{posting.id}"))
  end
end
