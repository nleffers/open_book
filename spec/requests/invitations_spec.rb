require "rails_helper"

RSpec.describe "Invitations", type: :request do
  include ActiveJob::TestHelper

  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }
  let(:invitation) { novel.invitations.create!(email_address: "four@example.com") }
  let(:token) { invitation.generate_token_for(:acceptance) }

  def invite(email_address)
    post project_invitations_path(novel), params: { invitation: { email_address: } }
  end

  describe "sending one" do
    before { sign_in_as users(:one) }

    it "emails the person, and lists them as invited" do
      expect { invite " Four@example.com " }.to have_enqueued_mail(InvitationsMailer, :invite).and change(novel.invitations, :count).by(1)
      expect(response).to redirect_to(project_path(novel))
      follow_redirect!
      expect(response.body).to include("Invite sent to four@example.com.", "Invited", "Cancel the invite to four@example.com")
      expect(novel.readerships.current.count).to eq(1)
    end

    it "sends a new link when someone is invited again" do
      invitation
      travel(3.days) do
        expect { invite "four@example.com" }.to have_enqueued_mail(InvitationsMailer, :invite).and change(Invitation, :count).by(0)
        expect(invitation.reload.updated_at).to be_within(1.minute).of(Time.current)
      end
    end

    it "says why someone can't be invited, and sends nothing" do
      { "two@example.com" => "They're already a reader of this project.", "one@example.com" => "That's your own email address." }.each do |email_address, reason|
        expect { invite email_address }.not_to have_enqueued_mail
        expect(flash[:alert]).to eq(reason)
      end
    end

    it "can be cancelled, which stops the link working" do
      token
      delete project_invitation_path(novel, invitation)
      expect(response).to redirect_to(project_path(novel))
      get invitation_path(token)
      expect(response).to have_http_status(:not_found)
      expect(response.body).to include("doesn't work any more")
    end

    it "isn't possible for a reader or a stranger" do
      [ users(:two), users(:three) ].each do |user|
        sign_in_as user
        expect { invite "five@example.com" }.not_to have_enqueued_mail
        expect(response).to have_http_status(:not_found)
        delete project_invitation_path(novel, invitation)
        expect(response).to have_http_status(:not_found)
      end
      expect(invitation.reload).to be_persisted
    end
  end

  describe "in the app" do
    def html = Nokogiri::HTML5(response.body)
    def bell = html.at_css("#notification_bell")["aria-label"]
    def button(text) = html.css("main form").find { |form| form.at_css("button").text == text }

    before { invitation }

    it "shows with the notifications, and can be accepted there" do
      users(:four).update!(in_app_notifications: false)
      sign_in_as users(:four)
      get notifications_path
      expect(bell).to eq("Notifications, 1 unread")
      expect(response.body).to include("Ada One invited you to read The Lighthouse")
      expect(response.body).not_to include("No notifications yet.")

      post button("Accept")["action"]
      expect(response).to redirect_to(project_path(novel))
      follow_redirect!
      expect(bell).to eq("Notifications")
    end

    it "can be declined, which deletes it without making them a reader" do
      sign_in_as users(:four)
      get notifications_path
      delete button("Decline")["action"]
      expect(response).to redirect_to(notifications_path)
      follow_redirect!
      expect(response.body).to include("Declined the invite to read The Lighthouse.", "No notifications yet.")
      expect(bell).to eq("Notifications")
      expect(Invitation.count).to eq(0)
      expect(novel.reading_users).not_to include(users(:four))
    end

    it "is only shown to the person it's for, and only for 7 days" do
      sign_in_as users(:three)
      get notifications_path
      expect(response.body).to include("No notifications yet.")
      delete project_invitation_path(novel, invitation)
      expect(response).to have_http_status(:not_found)

      sign_in_as users(:four)
      travel(7.days + 1.minute) do
        get notifications_path
        expect(response.body).to include("No notifications yet.")
        expect(bell).to eq("Notifications")
      end
    end

    it "isn't shown in the demo" do
      users(:four).update!(demo: true)
      sign_in_as users(:four)
      get notifications_path
      expect(response.body).to include("No notifications yet.")
      expect(bell).to eq("Notifications")
    end
  end

  describe "accepting one" do
    it "is a button, so opening the link doesn't accept it" do
      sign_in_as users(:four)
      get invitation_path(token)
      expect(response.body).to include("The Lighthouse", "Accept")
      expect(novel.readerships.current.where(user: users(:four))).to be_empty
    end

    it "makes the person a reader" do
      sign_in_as users(:four)
      post invitation_acceptance_path(token)
      readership = novel.readerships.current.find_by!(user: users(:four))
      expect(response).to redirect_to(project_path(novel))
      expect(flash[:notice]).to include(readership.pseudonym)
      get invitation_path(token)
      expect(response).to have_http_status(:not_found)
    end

    it "only works for the address it was sent to" do
      sign_in_as users(:three)
      get invitation_path(token)
      expect(response.body).to include("This invite is for another email address")
      expect(response.body).not_to include("four@example.com")
      post invitation_acceptance_path(token)
      expect(novel.readerships.current.where(user: users(:three))).to be_empty
      expect(invitation.reload).to be_persisted
    end

    it "lets someone with an account sign in, and come back to it" do
      get invitation_path(token)
      expect(response.body).to include("Sign in to accept")
      sign_in_as users(:four)
      expect(response).to redirect_to(invitation_url(token))
    end

    it "lets someone without an account sign up with the address filled in, and come back to it" do
      invitation = novel.invitations.create!(email_address: "new@example.com")
      token = invitation.generate_token_for(:acceptance)
      get invitation_path(token)
      expect(response.body).to include("Sign up to accept")

      get new_registration_path(invitation: token)
      expect(Nokogiri::HTML5(response.body).at_css("#user_email_address")["value"]).to eq("new@example.com")
      expect(Nokogiri::HTML5(response.body).at_css("input[name=invitation]")["value"]).to eq(token)
      expect { post registration_path, params: { invitation: token, user: sign_up_as("New@example.com") } }.not_to have_enqueued_mail(RegistrationsMailer)
      expect(response).to redirect_to(invitation_url(token))
      post invitation_acceptance_path(token)
      expect(novel.reading_users.find_by(email_address: "new@example.com")).to be_present
    end

    it "only skips confirming the address it was sent to, with its own link" do
      invitation = novel.invitations.create!(email_address: "new@example.com")
      token = invitation.generate_token_for(:acceptance)
      { "other@example.com" => token, "new@example.com" => "made-up" }.each do |email_address, link|
        expect { post registration_path, params: { invitation: link, user: sign_up_as(email_address) } }.to have_enqueued_mail(RegistrationsMailer, :confirm)
        expect(User.find_by!(email_address:).sessions).to be_empty
        post invitation_acceptance_path(token)
        expect(response).to redirect_to(new_session_path)
      end
    end

    def sign_up_as(email_address)
      { name: "New Reader", email_address:, password: "correct horse battery staple", password_confirmation: "correct horse battery staple", adult_confirmation: "1" }
    end

    it "needs sign-in" do
      post invitation_acceptance_path(token)
      expect(response).to redirect_to(new_session_path)
    end

    it "doesn't work after 7 days, or with a made-up link" do
      token
      sign_in_as users(:four)
      travel(7.days + 1.minute) do
        post invitation_acceptance_path(token)
        expect(response).to have_http_status(:not_found)
      end
      get invitation_path("made-up")
      expect(response).to have_http_status(:not_found)
    end
  end
end
