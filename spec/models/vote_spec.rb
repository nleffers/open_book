require "rails_helper"

RSpec.describe Vote, type: :model do
  include ActiveJob::TestHelper

  fixtures :users, :series, :projects, :readerships, :drafts, :chapters

  let(:chapter) { chapters(:opening) }
  let(:comment) { chapter.comments.create!(readership: nil, body: "Wait and see", start_offset: 4, end_offset: 8) }

  def vote(agree, readership: readerships(:reader))
    comment.votes.build(readership:, agree:)
  end

  it "agrees or disagrees, and has to be one of them" do
    expect(vote(true)).to be_valid
    expect(vote(false)).to be_valid
    expect(vote(nil)).not_to be_valid
  end

  it "can't be on the reader's own comment" do
    own = chapter.comments.create!(readership: readerships(:reader), body: "Why twice?", start_offset: 4, end_offset: 8)
    expect(own.votes.build(readership: readerships(:reader), agree: true)).not_to be_valid
  end

  it "is one per reader for each comment" do
    vote(true).save!
    expect { vote(false).save! }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  describe "live updates" do
    before do
      comment
      ActionCable.server.pubsub.clear
    end

    def broadcasts_to(audience)
      ActionCable.server.pubsub.broadcasts(Turbo::StreamsChannel.send(:stream_name_from, [ chapter, audience ]))
    end

    it "sends the writer the comment's votes, with who voted, every time they change" do
      record = vote(true)
      perform_enqueued_jobs { record.save! }
      expect(broadcasts_to(:writer).last).to include(%(targets=\\".votes_comment_#{comment.id}\\"), "1 agree:", "Quiet Heron (two@example.com)")

      perform_enqueued_jobs { record.update!(agree: false) }
      expect(broadcasts_to(:writer).last).to include("1 disagree:", "Quiet Heron (two@example.com)")
      expect(broadcasts_to(:writer).last).not_to include("1 agree:")

      perform_enqueued_jobs { record.destroy! }
      expect(broadcasts_to(:writer).last).not_to include("Quiet Heron")
    end

    it "never sends readers anything about votes" do
      perform_enqueued_jobs do
        vote(true).save!
        comment.votes.last.update!(agree: false)
        comment.votes.last.destroy!
      end
      expect(broadcasts_to(:readers)).to be_empty
    end
  end

  it "goes, without a broadcast, when its comment's project is deleted" do
    vote(true).save!
    expect { perform_enqueued_jobs { projects(:novel).destroy! } }.to change(described_class, :count).from(1).to(0)
  end

  it "stays, under the reader's pseudonym, when the reader is removed or deletes their account" do
    record = vote(true).tap(&:save!)
    users(:two).destroy!
    expect(record.reload.readership).to have_attributes(pseudonym: "Quiet Heron", user: nil, removed_at: be_present)
  end
end
