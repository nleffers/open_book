require "rails_helper"

RSpec.describe NotificationsMailer, type: :mailer do
  fixtures :users, :series, :projects, :readerships, :drafts, :chapters

  let(:readership) { readerships(:reader) }
  let(:mail) { described_class.new_chapters(readership, drafts(:first), new_draft: false) }

  it "goes to the reader, from Open Book, saying what's new" do
    expect(mail.to).to eq([ "two@example.com" ])
    expect(mail.from).to eq([ "no-reply@open-book-mail.nleffers.dev" ])
    expect(mail.subject).to eq("New chapters in The Lighthouse, draft 1")
    expect(mail.body.encoded).not_to include("one@example.com")
  end

  it "links to the draft, to turning these emails off and to the profile, in both the HTML and text parts" do
    [ mail.html_part, mail.text_part ].each do |part|
      expect(part.decoded).to include("http://example.com/projects/#{projects(:novel).id}/drafts/1", "http://example.com/profile")
      token = part.decoded[%r{http://example\.com/unsubscribes/([^\s"<]+)}, 1]
      expect(Readership.find_by_token_for(:unsubscribe, token)).to eq(readerships(:reader))
    end
  end

  describe "isn't sent" do
    def sent? = !mail.message.is_a?(ActionMailer::Base::NullMail)

    it "once the reader has turned emails off" do
      readership.update!(emails: false)
      expect(sent?).to be(false)
    end

    it "once the reader has turned emails off in their profile" do
      users(:two).update!(email_notifications: false)
      expect(sent?).to be(false)
    end

    it "once the reader has been removed" do
      readership.remove!
      expect(sent?).to be(false)
    end

    it "once the reader can't see the draft" do
      chapters(:opening).update!(viewable: false)
      expect(sent?).to be(false)
    end
  end
end
