require "rails_helper"

RSpec.describe Report, type: :model do
  include ActiveJob::TestHelper

  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  def reported_comment(body = "Rubbish")
    comment = chapters(:opening).comments.create!(readership: readerships(:reader), body:, start_offset: 4, end_offset: 8)
    ReportedComment.for(comment)
  end

  def report(reported_comment, by: users(:one)) = reported_comment.add_report(by:, note: "")
  def have_emailed(count) = have_enqueued_mail(ModerationMailer, :reported_comments).with(users(:moderator), count).once

  describe ".email_moderators" do
    it "sends each moderator one email about every comment reported since the last one, and nothing if there's nothing new" do
      first = reported_comment
      report first
      report first, by: users(:three)
      report reported_comment("Worse")
      expect { described_class.email_moderators }.to have_emailed(2)
      expect { described_class.email_moderators }.not_to have_enqueued_mail

      report first, by: users(:four)
      expect { described_class.email_moderators }.to have_emailed(1)
    end

    it "leaves out comments that were closed first, for good" do
      closed = reported_comment
      report closed
      closed.close!
      expect { described_class.email_moderators }.not_to have_enqueued_mail

      report closed
      expect { described_class.email_moderators }.to have_emailed(1)
    end

    it "waits until there's a moderator" do
      users(:moderator).update!(moderator: false)
      report reported_comment
      expect { described_class.email_moderators }.not_to have_enqueued_mail

      users(:moderator).update!(moderator: true)
      expect { described_class.email_moderators }.to have_emailed(1)
    end
  end
end
