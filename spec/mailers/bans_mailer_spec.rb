require "rails_helper"

RSpec.describe BansMailer, type: :mailer do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:reader) { readerships(:reader) }
  let(:ban) { reader.bans.create!(reason: "Rude <b>twice</b>") }

  def bodies(mail) = [ mail.html_part, mail.text_part ].map { _1.body.to_s }

  it "tells them why, and how to appeal, without naming the writer" do
    mail = described_class.banned(ban)
    expect(mail).to have_attributes(to: [ "two@example.com" ], subject: "You've been banned from The Lighthouse")
    bodies(mail).each do |body|
      expect(body).to include("by its writer", 30.days.from_now.strftime("%B %-d, %Y")).and match(%r{http://example.com/appeals/\S+})
      expect(body).not_to match(/Ada One|one@example.com/)
    end
    expect(mail.html_part.body.to_s).to include("Rude &lt;b&gt;twice&lt;/b&gt;")
  end

  it "says when it was a moderator" do
    reported_comment = ReportedComment.for(chapters(:opening).comments.create!(readership: reader, body: "Rubbish", start_offset: 4, end_offset: 8))
    mail = described_class.banned(reader.bans.create!(reason: "Rude", reported_comment:))
    expect(bodies(mail)).to all(include("by a moderator"))
  end

  it "tells them the answer" do
    ban.send_appeal("Sorry")
    ban.turn_down!
    expect(described_class.answered(ban)).to have_attributes(subject: "Your appeal about The Lighthouse was turned down")
    expect(bodies(described_class.answered(ban))).to all(include("The ban stays."))

    ban.lift!
    mail = described_class.answered(ban)
    expect(mail.subject).to eq("Your ban from The Lighthouse was lifted")
    expect(bodies(mail)).to all(include("you'll need a new invite"))
  end

  it "says so if another ban still applies" do
    readerships(:removed).update!(user: users(:two))
    readerships(:removed).bans.create!(reason: "Rude")
    ban.lift!
    expect(bodies(described_class.answered(ban))).to all(include("Another one still applies"))
  end

  describe "about a ban from the app" do
    let(:reported_comment) { ReportedComment.for(chapters(:opening).comments.create!(body: "Rubbish", start_offset: 4, end_offset: 8)).tap { _1.add_report(by: users(:three), note: "") } }
    let(:ban) { Ban.create!(user: users(:one), reason: "Rude", reported_comment:) }

    it "says when their projects will be deleted, if they have any" do
      mail = described_class.banned(ban)
      expect(mail).to have_attributes(to: [ "one@example.com" ], subject: "You've been banned from Open Book")
      expect(bodies(mail)).to all(include("They'll be deleted for good after #{30.days.from_now.strftime("%B %-d, %Y")}, unless you appeal"))

      ban.send_appeal("Sorry")
      ban.turn_down!
      expect(bodies(described_class.answered(ban))).to all(include("deleted for good after #{1.day.from_now.strftime("%B %-d, %Y")}."))
      ban.lift!
      expect(bodies(described_class.answered(ban))).to all(include("You can sign in again, and your readers can see your projects."))

      users(:one).projects.each(&:destroy!)
      expect(bodies(described_class.answered(ban.reload))).to all(include("You can sign in again."))
      expect(bodies(described_class.banned(ban))).not_to include(match(/projects now/))
    end
  end

  it "isn't sent once the account is deleted" do
    ban
    users(:two).destroy!
    expect(described_class.answered(Ban.find(ban.id)).message).to be_a(ActionMailer::Base::NullMail)
  end
end
