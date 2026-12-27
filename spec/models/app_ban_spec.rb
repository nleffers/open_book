require "rails_helper"

RSpec.describe Ban, "from the whole app", type: :model do
  include ActiveJob::TestHelper

  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:writer) { users(:one) }
  let(:reader) { users(:two) }
  let(:novel) { projects(:novel) }
  let(:posting) { Posting.create!(chapter: chapters(:opening)) }

  def reported_comment(readership = nil)
    comment = chapters(:opening).comments.create!(readership:, body: "Rubbish", start_offset: 4, end_offset: 8)
    ReportedComment.for(comment).tap { _1.add_report(by: users(:three), note: "") }
  end

  def ban(user = writer) = described_class.create!(user:, reason: "Rude", reported_comment: @reported ||= reported_comment)
  def sign_up(email_address) = User.new(name: "Again", email_address:, password: "plum-harbour-kettle-8317", adult_confirmation: "1")
  def run_daily_job = perform_enqueued_jobs(only: DeleteBannedProjectsJob) { described_class.delete_projects }

  it "needs a report, and someone who isn't banned already, or a demo, support or moderator account" do
    expect(described_class.new(user: writer, reason: "Rude")).not_to be_valid
    users(:four).update!(demo: true)
    [ :four, :support, :moderator ].each do |name|
      expect(described_class.new(user: users(name), reason: "Rude", reported_comment:)).not_to be_valid
    end
    ban
    expect(described_class.new(user: writer, reason: "Rude", reported_comment:)).not_to be_valid
    expect { described_class.new(user: writer, reason: "Rude", reported_comment:).save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "hides their projects while it lasts, which a ban from one project doesn't" do
    made = ban
    expect(made.hidden_projects).to match_array([ novel, projects(:sequel) ])
    made.lift!
    expect(made.hidden_projects).to be_empty
    expect(readerships(:reader).bans.create!(reason: "Rude").hidden_projects).to be_empty
  end

  it "ends their sessions, and an address change that's waiting" do
    writer.sessions.create!
    writer.update!(unconfirmed_email_address: "new@example.com")
    link = writer.generate_token_for(:email_confirmation)
    ban
    expect(writer.sessions).to be_empty
    expect(User.find_by_token_for(:email_confirmation, link)).to be_nil
    expect(writer.reload).to be_banned
    expect(reader).not_to be_banned
  end

  describe "their projects" do
    it "can't be seen by anyone, until it's lifted" do
      posting
      invitation = novel.invitations.create!(email_address: "four@example.com")
      notification = readerships(:reader).notifications.create!(draft: drafts(:first), new_draft: true)
      seen = -> {
        [ Project.visible_to(reader), Draft.visible_to(reader), Chapter.visible_to(reader), reader.reload.notifications,
          Posting.visible_to(users(:four)), users(:four).invitations, Invitation.not_hidden ].map(&:to_a)
      }
      before = seen.call
      expect(before).to eq([ [ novel ], [ drafts(:first) ], [ chapters(:opening) ], [ notification ], [ posting ], [ invitation ], [ invitation ] ])

      made = ban
      expect(seen.call).to all(be_empty)
      expect(NotificationsMailer.new_chapters(readerships(:reader), drafts(:first), new_draft: true).message).to be_a(ActionMailer::Base::NullMail)

      made.lift!
      expect(seen.call).to eq(before)
    end

    it "are other people's when a reader is banned, so those stay, with their comments" do
      comment = chapters(:opening).comments.create!(readership: readerships(:reader), body: "Rubbish", start_offset: 4, end_offset: 8)
      ban(reader)
      expect(Project.not_hidden).to include(novel)
      expect(comment.reload.body).to eq("Rubbish")
      expect(readerships(:reader).reload.removed_at).to be_nil
      expect(readerships(:reader).wants_emails?).to be(false)
    end
  end

  describe "deleting their projects" do
    def kept? = writer.projects.exists?

    it "happens once 30 days are up without an appeal" do
      ban
      travel(30.days - 1.minute) { run_daily_job && expect(kept?).to(be(true)) }
      travel(30.days + 1.minute) { run_daily_job }
      expect(kept?).to be(false)
      expect(User).to exist(writer.id)
      expect(ReportedComment.sole.body).to eq("Rubbish")
    end

    it "never happens while an appeal waits, and happens a day after it's turned down" do
      made = ban.tap { _1.send_appeal("Sorry") }
      travel 1.year
      run_daily_job
      expect(kept?).to be(true)

      made.turn_down!
      travel 23.hours
      run_daily_job
      expect(kept?).to be(true)
      travel 2.hours
      run_daily_job
      expect(kept?).to be(false)
    end

    it "doesn't happen if the ban is lifted, even just after the job was queued" do
      made = ban
      travel 31.days
      described_class.delete_projects
      expect(DeleteBannedProjectsJob).to have_been_enqueued.with(made)
      made.lift!
      perform_enqueued_jobs(only: DeleteBannedProjectsJob)
      expect(kept?).to be(true)
    end

    it "leaves everyone else's, whatever other bans there are" do
      readerships(:reader).bans.create!(reason: "Rude")
      sequel_of_theirs = reader.projects.create!(title: "Mine")
      travel 31.days
      run_daily_job
      expect(kept?).to be(true)
      expect(sequel_of_theirs.reload).to be_present
      expect(DeleteBannedProjectsJob).not_to have_been_enqueued
    end
  end

  describe "their email address" do
    it "can't be used again while they're banned, even once the account is deleted" do
      made = ban
      expect(sign_up("one@example.com")).not_to be_valid
      writer.reload.destroy!
      expect(sign_up("One@example.com")).not_to be_valid
      expect(sign_up("someone.else@example.com")).to be_valid
      expect(reader.update(unconfirmed_email_address: "one@example.com")).to be(false)
      expect(made.reload).to have_attributes(user: nil, from_app?: true, pseudonym: "Author")

      made.lift!
      expect(sign_up("one@example.com")).to be_valid
    end
  end
end
