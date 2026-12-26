require "rails_helper"

RSpec.describe Ban, type: :model do
  include ActiveJob::TestHelper

  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }
  let(:reader) { readerships(:reader) }
  let(:user) { users(:two) }
  let(:posting) { Posting.create!(chapter: chapters(:opening)) }

  def ban(readership = reader, **fields) = readership.bans.create!(reason: " Rude ", **fields)

  def reported_comment
    ReportedComment.for(chapters(:opening).comments.create!(readership: reader, body: "Rubbish", start_offset: 4, end_offset: 8))
  end

  it "needs a reason" do
    expect(ban.reason).to eq("Rude")
    expect(readerships(:removed).bans.new(reason: " ")).not_to be_valid
  end

  it "ends their access to the project, Open Mic too, and nobody else's" do
    posting
    ban
    expect(user.reload).to be_banned_from(novel)
    expect(Project.visible_to(user)).to be_empty
    expect(Posting.visible_to(user)).to be_empty
    expect(user).not_to be_banned_from(projects(:sequel))
    expect(users(:four)).not_to be_banned_from(novel)
    expect(Posting.visible_to(users(:four))).to eq([ posting ])
  end

  it "ends their access under a pseudonym they have now, when it's for one they had before" do
    now = posting.readership_for(users(:three))
    ban(readerships(:removed))
    expect(now.reload.removed_at).to be_present
    expect(Posting.visible_to(users(:three))).to be_empty
  end

  it "keeps their comments" do
    comment = chapters(:opening).comments.create!(readership: reader, body: "Rubbish", start_offset: 4, end_offset: 8)
    ban
    expect(comment.reload).to have_attributes(body: "Rubbish", deleted?: false)
  end

  describe "more than one" do
    it "can't be made by the same people for the same pseudonym, until it's lifted" do
      first = ban
      expect(reader.bans.new(reason: "Rude")).not_to be_valid
      expect { reader.bans.new(reason: "Rude").save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
      first.lift!
      expect(reader.bans.new(reason: "Rude")).to be_valid
    end

    it "keeps them banned until every one is lifted, whoever made them and whichever pseudonym they're for" do
      other = posting.readership_for(users(:three))
      bans = [ ban(other), ban(readerships(:removed)), ban(readerships(:removed), reported_comment:) ]
      expect(bans.map { _1.lift!; users(:three).banned_from?(novel) }).to eq([ true, true, false ])
    end
  end

  describe "after the account is deleted" do
    def sign_up(email_address) = User.create!(name: "Again", email_address:, password: "plum-harbour-kettle-8317", adult_confirmation: "1")

    it "still applies to a new one with the same address, and says nothing about whose it was" do
      made = ban
      user.reload.destroy!
      expect(made.reload.email_address_digest).to match(/\A\h{64}\z/)
      expect(sign_up("someone.else@example.com")).not_to be_banned_from(novel)
      again = sign_up("Two@Example.com")
      expect(again).to be_banned_from(novel)

      # And once more.
      again.destroy!
      again = sign_up("two@example.com")
      expect(again).to be_banned_from(novel)

      made.lift!
      expect(made.email_address_digest).to be_nil
      expect(again).not_to be_banned_from(novel)
    end

    it "keeps nothing if the ban was lifted first" do
      made = ban.tap(&:lift!)
      user.reload.destroy!
      expect(made.reload.email_address_digest).to be_nil
    end
  end

  describe "appealing" do
    it "can be done once, within 30 days" do
      made = ban
      expect(made.send_appeal("  ")).to be(false)
      made.reload
      travel(30.days - 1.minute) { expect(made.can_be_appealed?).to be(true) }
      travel(30.days + 1.minute) { expect(made.can_be_appealed?).to be(false) }

      expect(made.send_appeal("Sorry")).to be(true)
      expect(made).to have_attributes(can_be_appealed?: false, appeal_waiting?: true)
      expect(users(:one).appeals_waiting).to eq([ made ])
    end

    it "is over once it's turned down, and the ban can still be lifted" do
      made = ban.tap { _1.send_appeal("Sorry") }
      expect { made.turn_down! }.to have_enqueued_mail(BansMailer, :answered).with(made)
      expect(made).to have_attributes(current?: true, appeal_waiting?: false)
      expect(users(:one).appeals_waiting).to be_empty
      expect { made.turn_down! }.not_to have_enqueued_mail

      expect { made.lift! }.to have_enqueued_mail(BansMailer, :answered).with(made)
      expect { made.lift! }.not_to have_enqueued_mail
      expect(made).not_to be_current
    end

    it "goes to moderators for theirs, and not to the writer's bell" do
      ban(reported_comment:).send_appeal("Sorry")
      expect(users(:one).appeals_waiting).to be_empty
      expect(described_class.by_moderators.with_appeal_waiting.count).to eq(1)
    end

    it "puts the ones waiting first" do
      waiting = ban(reported_comment:).tap { _1.send_appeal("Sorry") }
      newer = ban(readerships(:removed), reported_comment:)
      expect(described_class.appeals_first).to eq([ waiting, newer ])
      waiting.turn_down!
      expect(described_class.appeals_first).to eq([ newer, waiting ])
    end
  end

  it "goes when the project does" do
    ban
    novel.reload.destroy!
    expect(described_class.count).to eq(0)
  end
end
