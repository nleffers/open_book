require "rails_helper"

RSpec.describe InvitationsMailer, type: :mailer do
  fixtures :users, :series, :projects

  let(:invitation) { projects(:novel).invitations.create!(email_address: "four@example.com") }
  let(:mail) { described_class.invite(invitation) }

  it "goes to the address invited, from Open Book, naming the project" do
    expect(mail.to).to eq([ "four@example.com" ])
    expect(mail.from).to eq([ "no-reply@open-book-mail.nleffers.dev" ])
    expect(mail.subject).to eq("A writer invited you to read The Lighthouse")
  end

  it "uses the pen name, and never the writer's email address" do
    projects(:novel).update!(pen_name: "A. Keeper")
    expect(mail.subject).to eq("A. Keeper invited you to read The Lighthouse")
    expect(mail.body.encoded).not_to include("one@example.com")
  end

  it "links to the invite, in both the HTML and text parts" do
    [ mail.html_part, mail.text_part ].each do |part|
      token = part.decoded[%r{http://example\.com/invitations/([^\s"<]+)}, 1]
      expect(Invitation.find_by_token_for(:acceptance, token)).to eq(invitation)
      expect(part.decoded).to include("7 days")
    end
  end
end
