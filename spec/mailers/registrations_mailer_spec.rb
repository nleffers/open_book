require "rails_helper"

RSpec.describe RegistrationsMailer, type: :mailer do
  fixtures :users

  it "goes to the address they signed up with, and links to confirming it in both the HTML and text parts" do
    mail = described_class.confirm(users(:one))
    expect(mail).to have_attributes(to: [ "one@example.com" ], subject: "Confirm your email address")
    [ mail.html_part, mail.text_part ].each do |part|
      token = part.decoded[%r{http://example\.com/registration_confirmations/([^\s"<]+)}, 1]
      expect(User.find_by_token_for(:registration_confirmation, token)).to eq(users(:one))
    end
  end
end
