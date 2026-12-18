require "rails_helper"

RSpec.describe PasswordsMailer, type: :mailer do
  fixtures :users

  describe "#reset" do
    let(:user) { users(:one) }
    let(:mail) { described_class.reset(user) }

    it "goes to the reader, from Open Book" do
      expect(mail.to).to eq([ "one@example.com" ])
      expect(mail.from).to eq([ "no-reply@open-book-mail.nleffers.dev" ])
      expect(mail.subject).to eq("Reset your password")
    end

    it "links to the reset form with a token for that reader, in both the HTML and text parts" do
      [ mail.html_part, mail.text_part ].each do |part|
        token = part.decoded[%r{http://example\.com/passwords/([^/]+)/edit}, 1]
        expect(User.find_by_password_reset_token(token)).to eq(user)
      end
    end
  end
end
