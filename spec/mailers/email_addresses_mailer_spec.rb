require "rails_helper"

RSpec.describe EmailAddressesMailer, type: :mailer do
  fixtures :users

  let(:user) { users(:one).tap { _1.update!(unconfirmed_email_address: "new@example.com") } }
  let(:mail) { described_class.confirm(user) }

  it "goes to the new address, from Open Book, without the old one" do
    expect(mail.to).to eq([ "new@example.com" ])
    expect(mail.from).to eq([ "no-reply@open-book-mail.nleffers.dev" ])
    expect(mail.subject).to eq("Confirm your new email address")
    expect(mail.body.encoded).not_to include("one@example.com")
  end

  it "links to confirming it, in both the HTML and text parts" do
    [ mail.html_part, mail.text_part ].each do |part|
      token = part.decoded[%r{http://example\.com/email_confirmations/([^\s"<]+)}, 1]
      expect(User.find_by_token_for(:email_confirmation, token)).to eq(user)
    end
  end
end
