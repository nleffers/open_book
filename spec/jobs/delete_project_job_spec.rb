require "rails_helper"

RSpec.describe DeleteProjectJob, type: :job do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  it "deletes the project and everything in it, and no other project" do
    comment = chapters(:opening).comments.create!(readership: readerships(:reader), body: "Lovely.", start_offset: 0, end_offset: 3)
    Posting.create!(chapter: comment.chapter)
    described_class.perform_now(projects(:novel))
    expect(Project.all).to eq([ projects(:sequel) ])
    expect([ Draft, Chapter, Comment, Posting, Readership ].map(&:count)).to all(eq(0))
  end
end
