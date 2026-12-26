require "rails_helper"

RSpec.describe ModeratorEmail do
  include ActiveJob::TestHelper

  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  def reported_comment(body = "Rubbish")
    comment = chapters(:opening).comments.create!(readership: readerships(:reader), body:, start_offset: 4, end_offset: 8)
    ReportedComment.for(comment)
  end

  def report(reported_comment, by: users(:one)) = reported_comment.add_report(by:, note: "")
  def ban(readership = :reader, **fields) = readerships(readership).bans.create!(reason: "Rude", **fields)
  def deliver = described_class.deliver
  def have_emailed(reported, appeals) = have_enqueued_mail(ModerationMailer, :news).with(users(:moderator), reported, appeals).once
  def have_emailed_nothing = have_enqueued_mail(ModerationMailer, :news).exactly(0).times

  it "counts every comment reported since the last one, once, and isn't sent if there's nothing new" do
    first = reported_comment
    report first
    report first, by: users(:three)
    report reported_comment("Worse")
    expect { deliver }.to have_emailed(2, 0)
    expect { deliver }.to have_emailed_nothing

    report first, by: users(:four)
    expect { deliver }.to have_emailed(1, 0)
  end

  it "counts appeals against moderators' bans, but not writers'" do
    ban.send_appeal("Sorry")
    by_moderator = ban(reported_comment:)
    expect { deliver }.to have_emailed_nothing

    by_moderator.send_appeal("Sorry")
    expect { deliver }.to have_emailed(0, 1)
    expect { deliver }.to have_emailed_nothing
  end

  it "leaves out what was dealt with first, for good" do
    closed = reported_comment
    report closed
    closed.close!
    ban(reported_comment: closed).tap { _1.send_appeal("Sorry") }.lift!
    expect { deliver }.to have_emailed_nothing

    report closed
    expect { deliver }.to have_emailed(1, 0)
  end

  it "waits until there's a moderator" do
    users(:moderator).update!(moderator: false)
    report reported_comment
    expect { deliver }.to have_emailed_nothing

    users(:moderator).update!(moderator: true)
    expect { deliver }.to have_emailed(1, 0)
  end
end
