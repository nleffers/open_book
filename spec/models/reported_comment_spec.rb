require "rails_helper"

RSpec.describe ReportedComment, type: :model do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:comment) { chapters(:opening).comments.create!(readership: readerships(:reader), body: "Rubbish", start_offset: 4, end_offset: 8) }
  let(:reported_comment) { described_class.for(comment) }

  it "is one for each comment, with who made it and where" do
    expect(reported_comment).to have_attributes(comment:, project: projects(:novel), commenter: users(:two), pseudonym: "Quiet Heron", commenter_name: "Quiet Heron")
    expect(described_class.for(comment)).to eq(reported_comment)

    by_the_writer = chapters(:opening).comments.create!(body: "Thanks", start_offset: 4, end_offset: 8)
    expect(described_class.for(by_the_writer)).to have_attributes(commenter: users(:one), pseudonym: nil, commenter_name: "Author")
  end

  it "takes one report from each person while it's open, with what the comment said then" do
    reported_comment.add_report(by: users(:one), note: " Rude \n")
    reported_comment.add_report(by: users(:one), note: "Still rude")
    comment.update!(body: "Utter rubbish")
    reported_comment.add_report(by: users(:three), note: " ")
    expect(reported_comment.reports.map { [ _1.reporter, _1.body, _1.note ] }).to eq([ [ users(:one), "Rubbish", "Rude" ], [ users(:three), "Utter rubbish", nil ] ])
  end

  it "is opened again by a new report, from the same person too" do
    reported_comment.add_report(by: users(:one), note: "")
    reported_comment.close!
    expect(reported_comment).not_to be_reported_by(users(:one))

    reported_comment.add_report(by: users(:one), note: "")
    expect(reported_comment).to have_attributes(closed?: false, reports: have_attributes(size: 2))
  end

  it "lists open ones first, and then the one reported last" do
    older, closed, newer = 3.times.map do |i|
      travel 1.minute
      other = chapters(:opening).comments.create!(body: "Comment #{i}", start_offset: 4, end_offset: 8)
      described_class.for(other).tap { _1.add_report(by: users(:two), note: "") }
    end
    closed.close!
    expect(described_class.in_order).to eq([ newer, older, closed ])

    travel 1.minute
    older.add_report(by: users(:three), note: "")
    expect(described_class.in_order).to eq([ older, newer, closed ])
  end

  describe "when something it's about is deleted" do
    before { reported_comment.add_report(by: users(:three), note: "Rude") }

    it "keeps what the comment said, whoever deletes it" do
      expect(reported_comment).to be_comment_up
      # The only comment on its passage, so nothing's left of it.
      comment.remove!
      expect(described_class.find(reported_comment.id)).to have_attributes(comment: nil, comment_up?: false, body: "Rubbish")
    end

    it "stays when the project is deleted" do
      projects(:novel).destroy!
      expect(described_class.find(reported_comment.id)).to have_attributes(project: nil, comment: nil, commenter: users(:two), body: "Rubbish")
    end

    it "stays when the accounts are deleted, without them" do
      reported_comment.identity_checks.create!(moderator: users(:moderator))
      [ :one, :two, :three, :moderator ].each { users(_1).reload.destroy! }
      expect(described_class.find(reported_comment.id)).to have_attributes(commenter: nil, pseudonym: "Quiet Heron", body: "Rubbish")
      expect(reported_comment.reports.reload.sole.reporter).to be_nil
      expect(reported_comment.identity_checks.reload.sole.moderator).to be_nil
    end
  end
end
