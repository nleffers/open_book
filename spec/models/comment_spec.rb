require "rails_helper"

RSpec.describe Comment, type: :model do
  include ActiveJob::TestHelper

  fixtures :users, :series, :projects, :readerships, :drafts, :chapters

  let(:chapter) { chapters(:opening) }

  def comment_on(start_offset, end_offset, readership: readerships(:reader), body: "Lovely")
    chapter.comments.build(readership:, body:, start_offset:, end_offset:)
  end

  it "is about a passage: from where it starts to where it ends, counted in characters" do
    expect(comment_on(4, 8)).to be_valid
    expect(comment_on(0, 1)).to be_valid
  end

  it "refuses a passage with no words in it, or one that's back to front or before the start" do
    { [ 4, 4 ] => "End offset must be greater than 4", [ 8, 4 ] => "End offset must be greater than 8",
      [ -1, 4 ] => "Start offset must be greater than or equal to 0" }.each do |(start_offset, end_offset), message|
      expect(comment_on(start_offset, end_offset).tap(&:valid?).errors.full_messages).to eq([ message ])
    end
  end

  it "only takes whole numbers" do
    expect(comment_on(1.5, 4).tap(&:valid?).errors.full_messages).to eq([ "Start offset must be an integer" ])
  end

  it "has to say something" do
    expect(comment_on(4, 8, body: " ").tap(&:valid?).errors.full_messages).to eq([ "Body can't be blank" ])
  end

  it "can be the writer's, who has no readership" do
    expect(comment_on(4, 8, readership: nil)).to be_valid
  end

  describe "overlapping passages" do
    before do
      [ [ 0, 30 ], [ 4, 20 ], [ 9, 15 ] ].each { |from, to| comment_on(from, to).save! }
    end

    it "allows at most 3 over any word" do
      expect(comment_on(10, 12).tap(&:valid?).errors.full_messages).to eq([ "Too many comments overlap here" ])
      expect(comment_on(25, 35)).to be_valid
    end

    it "always allows another comment on exactly the same words" do
      expect(comment_on(9, 15)).to be_valid
    end

    it "doesn't count a passage that only touches another" do
      expect(comment_on(15, 18)).to be_valid
      expect(comment_on(14, 18)).not_to be_valid
    end

    it "only counts passages in the same chapter" do
      expect(chapters(:storm).comments.build(readership: readerships(:reader), body: "Hm", start_offset: 10, end_offset: 12)).to be_valid
    end
  end

  describe "live updates" do
    def broadcast_to(audience)
      ActionCable.server.pubsub.broadcasts(Turbo::StreamsChannel.send(:stream_name_from, [ chapter, audience ])).join
    end

    it "sends a new comment to the writer with who wrote it, and to readers with only the pseudonym" do
      perform_enqueued_jobs { comment_on(4, 8, body: "Why twice?").save! }

      expect(broadcast_to(:writer)).to include("Quiet Heron", "two@example.com", "Why twice?", 'target=\\"comments\\"')
      expect(broadcast_to(:readers)).to include("Quiet Heron", "Why twice?")
      expect(broadcast_to(:readers)).not_to include("@example.com")
    end

    it "sends it to Open Mic too while the chapter is there, with vote buttons for Open Mic, and the writer only a pseudonym for an Open Mic reader" do
      perform_enqueued_jobs { comment_on(4, 8).save! }
      expect(broadcast_to(:open_mic)).to be_empty

      posting = Posting.create!(chapter:)
      perform_enqueued_jobs { comment_on(4, 8, readership: posting.readership_for(users(:four)), body: "From Open Mic").save! }
      expect(broadcast_to(:open_mic)).to include("From Open Mic", "/open_mic/#{posting.id}/comments/")
      expect(broadcast_to(:open_mic)).not_to include("@example.com")
      expect(broadcast_to(:writer)).to include("From Open Mic")
      expect(broadcast_to(:writer)).not_to include("four@example.com")
    end
  end

  it "goes when its project is deleted" do
    comment_on(4, 8).save!
    comment_on(4, 8, readership: nil).save!
    expect { projects(:novel).destroy! }.to change(described_class, :count).from(2).to(0)
  end

  it "stays, under the reader's pseudonym, when the reader deletes their account" do
    comment = comment_on(4, 8).tap(&:save!)
    users(:two).destroy!
    expect(comment.reload.readership).to have_attributes(pseudonym: "Quiet Heron", user: nil)
  end

  it "stays when its reader is removed from the project" do
    comment = comment_on(4, 8).tap(&:save!)
    readerships(:reader).remove!
    expect(comment.reload.readership.pseudonym).to eq("Quiet Heron")
  end
end
