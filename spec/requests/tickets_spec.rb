require "rails_helper"

RSpec.describe "Reporting a problem", type: :request do
  fixtures :users

  def html = Nokogiri::HTML5(response.body)

  it "is linked from the header, signed in or not" do
    get new_session_path
    expect(html.at_css("header a[href='/tickets/new']").text).to eq("Report a problem")

    sign_in_as users(:two)
    get root_path
    expect(html.at_css("header a[href='/tickets/new']").text).to eq("Report a problem")
  end

  it "asks someone who isn't signed in for an email address, and keeps it" do
    get new_ticket_path
    expect(html.at_css("input[name='ticket[email_address]']")).to be_present

    expect { post tickets_path, params: { ticket: { body: "I can't sign in", email_address: "someone@example.com" } } }
      .to change(Ticket, :count).by(1)
    expect(Ticket.last).to have_attributes(user: nil, email_address: "someone@example.com", body: "I can't sign in")
    expect(response).to redirect_to(new_ticket_path)
  end

  it "won't take one without an email address from someone who isn't signed in" do
    expect { post tickets_path, params: { ticket: { body: "I can't sign in" } } }.not_to change(Ticket, :count)
    expect(response).to have_http_status(:unprocessable_content)
    expect(html.at_css("#error_explanation").text).to include("stopped this from being sent", "Email address can't be blank")
  end

  it "takes a signed-in user's account and address, without asking" do
    sign_in_as users(:two)
    get new_ticket_path
    expect(html.at_css("input[name='ticket[email_address]']")).to be_nil

    post tickets_path, params: { ticket: { body: "My upload failed" } }
    expect(Ticket.last).to have_attributes(user: users(:two), email_address: "two@example.com")
  end
end
