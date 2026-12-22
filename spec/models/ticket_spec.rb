require "rails_helper"

RSpec.describe Ticket, type: :model do
  fixtures :users

  it "needs what the problem is" do
    expect(Ticket.new(email_address: "someone@example.com")).not_to be_valid
  end

  it "needs an email address to answer at from someone who isn't signed in" do
    expect(Ticket.new(body: "It broke")).not_to be_valid
    expect(Ticket.new(body: "It broke", email_address: "not an address")).not_to be_valid
    expect(Ticket.create!(body: "It broke", email_address: " Someone@Example.com ").email_address).to eq("someone@example.com")
  end

  it "keeps the account's address, so it still has one if the account is deleted" do
    ticket = Ticket.create!(body: "It broke", user: users(:two), email_address: "other@example.com")
    expect(ticket.email_address).to eq("two@example.com")

    users(:two).destroy!
    expect(ticket.reload).to have_attributes(user: nil, email_address: "two@example.com")
  end

  it "records when it was closed, once" do
    ticket = Ticket.create!(body: "It broke", email_address: "someone@example.com")
    expect(ticket).not_to be_closed

    ticket.close!
    closed_at = ticket.closed_at
    travel 1.hour
    ticket.close!
    expect(ticket.reload.closed_at).to eq(closed_at)
  end
end
