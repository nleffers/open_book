require "rails_helper"

RSpec.describe Invitation, type: :model do
  fixtures :users, :series, :projects, :readerships

  let(:novel) { projects(:novel) }
  let(:invitation) { novel.invitations.create!(email_address: " Four@Example.com ") }

  it "tidies the address, like an account's" do
    expect(invitation.email_address).to eq("four@example.com")
  end

  it "refuses the writer, a current reader, and anything that isn't an email address" do
    { "one@example.com" => "That's your own email address", "two@example.com" => "They're already a reader of this project",
      "not an address" => "Email address is invalid" }.each do |email_address, message|
      expect(novel.invitations.build(email_address:).tap(&:valid?).errors.full_messages).to eq([ message ])
    end
  end

  it "can invite a removed reader back" do
    expect(novel.invitations.build(email_address: "three@example.com")).to be_valid
  end

  it "only exists once for an address in a project" do
    invitation
    expect { novel.invitations.create!(email_address: "four@example.com") }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  describe "its link" do
    let(:token) { invitation.generate_token_for(:acceptance) }

    it "finds it for 7 days" do
      expect(described_class.find_by_token_for(:acceptance, token)).to eq(invitation)
      travel(7.days + 1.minute) { expect(described_class.find_by_token_for(:acceptance, token)).to be_nil }
    end

    it "stops working once it's gone" do
      invitation.destroy!
      expect(described_class.find_by_token_for(:acceptance, token)).to be_nil
    end
  end

  describe "accepting it" do
    it "makes the person a reader, with a new pseudonym, and deletes it" do
      readership = invitation.accept(users(:four))
      expect(readership).to have_attributes(project: novel, user: users(:four), pseudonym: be_present)
      expect(described_class.where(id: invitation.id)).to be_empty
    end

    it "doesn't add someone twice, if they became a reader in the meantime" do
      invitation
      novel.readerships.create!(user: users(:four))
      expect { invitation.accept(users(:four)) }.not_to change(Readership, :count)
      expect(described_class.where(id: invitation.id)).to be_empty
    end
  end

  it "goes when its project is deleted" do
    invitation
    projects(:novel).destroy!
    expect(described_class.where(id: invitation.id)).to be_empty
  end
end
