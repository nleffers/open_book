require "rails_helper"

RSpec.describe Notification, type: :model do
  include ActiveJob::TestHelper

  fixtures :users, :series, :projects, :readerships, :drafts, :chapters

  # Draft 1 has a chapter readers can see. Two reads the novel, and three used to.
  let(:draft) { drafts(:first) }

  describe "notifying readers" do
    it "tells every current reader, and says how many" do
      expect(draft.notify_readers(new_draft: false)).to eq(1)
      expect(described_class.all).to contain_exactly(have_attributes(readership: readerships(:reader), draft:, new_draft: false, read_at: nil))
    end

    it "tells nobody about a draft readers can't see" do
      expect(drafts(:second).notify_readers(new_draft: true)).to eq(0)
      expect(described_class.count).to eq(0)
    end
  end

  it "says whether it's a new draft or new chapters" do
    expect(draft.notifications.build(new_draft: true).message).to eq("Draft 1 of The Lighthouse is up")
    expect(draft.notifications.build(new_draft: false).message).to eq("New chapters in The Lighthouse, draft 1")
    draft.unit = "poem"
    expect(draft.notifications.build(new_draft: false).message).to eq("New poems in The Lighthouse, draft 1")
  end

  describe "when readers are notified" do
    def bell_broadcasts
      ActionCable.server.pubsub.broadcasts(Turbo::StreamsChannel.send(:stream_name_from, [ users(:two), :notifications ]))
    end

    def emails_queued = enqueued_jobs.count { |job| job["arguments"].first == "NotificationsMailer" }

    before { ActionCable.server.pubsub.clear }

    it "updates the reader's bell live, and emails them" do
      perform_enqueued_jobs(only: Turbo::Streams::ActionBroadcastJob) { draft.notify_readers(new_draft: false) }
      expect(bell_broadcasts.last).to include('target=\\"notification_bell\\"', "Notifications, 1 unread")
      expect(enqueued_jobs.map { |job| job["arguments"].first(2) }).to include([ "NotificationsMailer", "new_chapters" ])
    end

    it "doesn't email a reader who turned emails off for the project" do
      readerships(:reader).update!(emails: false)
      expect(draft.notify_readers(new_draft: false)).to eq(1)
      expect(emails_queued).to eq(0)
      expect(described_class.count).to eq(1)
    end

    it "doesn't email a reader who turned emails off in their profile, even if they're on for the project" do
      users(:two).update!(email_notifications: false)
      expect(draft.notify_readers(new_draft: false)).to eq(1)
      expect(emails_queued).to eq(0)
      expect(described_class.count).to eq(1)
    end

    it "only emails a reader who turned in-app notifications off" do
      users(:two).update!(in_app_notifications: false)
      expect(draft.notify_readers(new_draft: false)).to eq(1)
      expect(emails_queued).to eq(1)
      expect(described_class.count).to eq(0)
    end

    it "doesn't tell or count a reader who turned both off" do
      users(:two).update!(email_notifications: false, in_app_notifications: false)
      expect(draft.notify_readers(new_draft: false)).to eq(0)
      expect(emails_queued).to eq(0)
      expect(described_class.count).to eq(0)
    end
  end

  it "is read once, at the first time it's opened" do
    notification = draft.notifications.create!(readership: readerships(:reader))
    travel_to(1.day.ago) { notification.read! }
    expect { notification.read! }.not_to change { notification.reload.read_at }
  end

  it "only reaches a user through the projects they still read" do
    draft.notifications.create!(readership: readerships(:reader))
    draft.notifications.create!(readership: readerships(:removed))
    expect(users(:two).notifications.count).to eq(1)
    expect(users(:three).notifications.count).to eq(0)
  end

  it "goes when its draft's project is deleted" do
    draft.notifications.create!(readership: readerships(:reader))
    expect { projects(:novel).destroy! }.to change(described_class, :count).from(1).to(0)
  end

  describe "choosing what readers can see" do
    it "says which chapters readers couldn't see before" do
      expect(draft.make_viewable_only([ chapters(:opening).id, chapters(:storm).id ])).to eq([ chapters(:storm) ])
      expect(draft.make_viewable_only([ chapters(:storm).id ])).to eq([])
    end
  end
end
