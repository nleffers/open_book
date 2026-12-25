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

  it "is edited once its text has changed" do
    comment = comment_on(4, 8).tap(&:save!)
    expect(comment.reload).not_to be_edited
    comment.update!(body: "Lovely!")
    expect(comment.reload).to be_edited
  end

  describe "being unread" do
    it "is only for readers' comments that the writer hasn't seen, and that are still there" do
      unread = comment_on(4, 8).tap(&:save!)
      comment_on(4, 8, readership: nil).save!
      comment_on(4, 8).tap(&:save!).update_columns(read_at: Time.current)
      comment_on(4, 8).tap(&:save!).remove!
      expect(described_class.unread).to eq([ unread ])
      expect(chapter.comments.select(&:unread?)).to eq([ unread ])
    end

    it "ends when the writer reads it, without calling it edited" do
      comment = comment_on(4, 8).tap(&:save!)
      travel 1.minute
      users(:one).read_comments(chapter.comments)
      expect(comment.reload).to have_attributes(unread?: false, edited?: false, read_at: be_present)
    end

    it "never ends in the demo" do
      comment = comment_on(4, 8).tap(&:save!)
      users(:one).update!(demo: true)
      users(:one).read_comments(chapter.comments)
      expect(comment.reload).to be_unread
    end
  end

  describe "telling the writer" do
    def emails = enqueued_jobs.count { |job| job["arguments"].first(2) == [ "NotificationsMailer", "unread_comments" ] }

    it "sends one email for the first unread comment on a draft, and another only once they've all been read" do
      comment_on(4, 8).save!
      expect(emails).to eq(1)
      comment_on(9, 12).save!
      chapters(:storm).comments.create!(readership: readerships(:reader), body: "Hm", start_offset: 0, end_offset: 2)
      expect(emails).to eq(1)

      users(:one).read_comments(chapter.comments)
      comment_on(4, 8).save!
      expect(emails).to eq(1)

      users(:one).read_comments(drafts(:first).comments)
      comment_on(4, 8).save!
      expect(emails).to eq(2)
    end

    it "doesn't count the writer's own comments" do
      expect { comment_on(4, 8, readership: nil).save! }.not_to change { [ emails, users(:one).drafts_with_unread_comments.count ] }
    end

    it "counts drafts in the bell, not comments, until the writer turns off notifications in the app" do
      2.times { comment_on(4, 8).save! }
      expect(users(:one).drafts_with_unread_comments).to eq([ drafts(:first) ])
      expect(users(:two).drafts_with_unread_comments).to be_empty
      users(:one).update!(in_app_notifications: false)
      expect(users(:one).drafts_with_unread_comments).to be_empty
    end
  end

  describe "#remove!" do
    let(:comment) { comment_on(4, 8, body: "Too harsh").tap(&:save!) }

    it "erases what it said and its votes, and leaves a note under the same name while others are on the passage" do
      other = comment_on(4, 8, readership: nil).tap(&:save!)
      comment.votes.create!(readership: Posting.create!(chapter:).readership_for(users(:four)), agree: true)

      comment.remove!
      expect(comment.reload).to have_attributes(body: "", deleted?: true, edited?: false, readership: readerships(:reader))
      expect(comment.votes).to be_empty
      expect(chapter.comments.undeleted).to eq([ other ])
    end

    it "takes the notes too once nothing else is left on the passage, and leaves other passages alone" do
      other = comment_on(4, 8, readership: nil).tap(&:save!)
      elsewhere = comment_on(4, 9).tap(&:save!)
      comment.remove!
      expect { other.remove! }.to change(described_class, :count).from(3).to(1)
      expect(chapter.comments).to eq([ elsewhere ])
    end

    it "makes room for another passage" do
      comment
      [ [ 0, 30 ], [ 4, 20 ] ].each { |from, to| comment_on(from, to).save! }
      expect { comment.remove! }.to change { comment_on(5, 7).valid? }.from(false).to(true)
    end
  end

  describe "live updates" do
    # What's been broadcast is kept from one example to the next.
    before { ActionCable.server.pubsub.clear }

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

    describe "of a comment that's already there" do
      let!(:comment) { comment_on(4, 8, body: "Too harsh").tap(&:save!) }
      let(:audiences) { %i[ writer readers open_mic ] }

      before { Posting.create!(chapter:) }

      it "sends an edit to every page, without the buttons, which are different for each person" do
        perform_enqueued_jobs { comment.update!(body: "Kinder") }
        audiences.each do |audience|
          expect(broadcast_to(audience)).to include("Kinder", "(edited)", %(targets=\\".body_comment_#{comment.id}\\"))
          expect(broadcast_to(audience)).not_to include("Save")
        end
      end

      it "sends the note when it's deleted and others are on the passage" do
        comment_on(4, 8, readership: nil).save!
        perform_enqueued_jobs(only: Turbo::Streams::ActionBroadcastJob) { comment.remove! }
        audiences.each do |audience|
          expect(broadcast_to(audience)).to include("This comment was deleted by the commenter.", %(targets=\\".content_comment_#{comment.id}\\"))
        end
      end

      it "takes it off every page when nothing else is on the passage" do
        comment.remove!
        audiences.each do |audience|
          expect(broadcast_to(audience)).to include("remove", %(targets=\\".comment_#{comment.id}\\"))
        end
      end

      it "sends nothing when its project is deleted" do
        projects(:novel).destroy!
        audiences.each { |audience| expect(broadcast_to(audience)).to be_empty }
      end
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
