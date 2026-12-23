require "rails_helper"

RSpec.describe "Notifications", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }

  def show(draft, chapter_ids)
    patch project_draft_viewable_chapters_path(novel, draft.number), params: { draft: { viewable_chapter_ids: chapter_ids } }
    follow_redirect!
  end

  def offer(draft_number) = Nokogiri::HTML5(response.body).at_css("form[action='/projects/#{novel.id}/drafts/#{draft_number}/notifications']")

  describe "the offer, after the writer chooses what readers can see" do
    before { sign_in_as users(:one) }

    it "offers to tell readers about new chapters" do
      show drafts(:first), [ chapters(:opening).id, chapters(:storm).id ]
      expect(offer(1).at_css("button").text).to eq("Notify readers")
      expect(offer(1).at_css("input[name=new_draft]")["value"]).to eq("false")
    end

    it "calls it a new draft when readers couldn't see any of it before" do
      chapter = drafts(:second).chapters.create!(position: 1, title: "Again", body_html: "<p>Again.</p>")
      show drafts(:second), [ chapter.id ]
      expect(offer(2).at_css("input[name=new_draft]")["value"]).to eq("true")
    end

    it "doesn't offer when nothing new can be seen, or there are no readers" do
      show drafts(:first), [ chapters(:opening).id ]
      expect(offer(1)).to be_nil

      readerships(:reader).remove!
      show drafts(:first), [ chapters(:opening).id, chapters(:storm).id ]
      expect(offer(1)).to be_nil
    end
  end

  describe "notifying" do
    it "tells the readers, then says how many" do
      sign_in_as users(:one)
      expect { post project_draft_notifications_path(novel, 1), params: { new_draft: "false" } }.to change(Notification, :count).by(1)
      expect(Notification.last).to have_attributes(readership: readerships(:reader), new_draft: false)
      follow_redirect!
      expect(response.body).to include("Notified 1 reader.")
    end

    it "is only for the writer" do
      [ users(:two), users(:four) ].each do |user|
        sign_in_as user
        expect { post project_draft_notifications_path(novel, 1) }.not_to change(Notification, :count)
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe "the bell and the list" do
    let!(:notification) { drafts(:first).notifications.create!(readership: readerships(:reader)) }

    it "shows the unread count in the header, and lists them" do
      sign_in_as users(:two)
      get notifications_path
      expect(Nokogiri::HTML5(response.body).at_css("#notification_bell")["aria-label"]).to eq("Notifications, 1 unread")
      expect(response.body).to include("New chapters in The Lighthouse, draft 1")
    end

    it "marks one read when it's opened, and goes to its draft" do
      sign_in_as users(:two)
      get notification_path(notification)
      expect(response).to redirect_to(project_draft_path(novel, 1))
      expect(notification.reload.read_at).to be_present

      get notifications_path
      expect(Nokogiri::HTML5(response.body).at_css("#notification_bell")["aria-label"]).to eq("Notifications")
    end

    it "keeps them to their own reader, and drops them once the reader is removed" do
      sign_in_as users(:four)
      get notification_path(notification)
      expect(response).to have_http_status(:not_found)

      readerships(:reader).remove!
      sign_in_as users(:two)
      get notifications_path
      expect(response.body).to include("No notifications yet.")
    end
  end

  describe "turning emails off" do
    it "lets a reader turn them off and on from the project page" do
      sign_in_as users(:two)
      patch project_readership_path(novel, readerships(:reader)), params: { readership: { emails: "0" } }
      expect(readerships(:reader).reload.emails).to be(false)
      patch project_readership_path(novel, readerships(:reader)), params: { readership: { emails: "1" } }
      expect(readerships(:reader).reload.emails).to be(true)
    end

    it "isn't for the writer, another reader or a stranger" do
      projects(:novel).readerships.create!(user: users(:three))
      [ users(:one), users(:three), users(:four) ].each do |user|
        sign_in_as user
        patch project_readership_path(novel, readerships(:reader)), params: { readership: { emails: "0" } }
        expect(response).to have_http_status(:not_found)
      end
    end

    it "leads to the profile from the project's page instead, when emails are off there" do
      sign_in_as users(:two)
      get project_path(novel)
      expect(response.body).to include("Email me when there are new drafts and chapters")

      users(:two).update!(email_notifications: false)
      get project_path(novel)
      expect(response.body).not_to include("Email me when there are new drafts and chapters")
      expect(Nokogiri::HTML5(response.body).at_css("main a[href='/profile']").text).to eq("your profile")
    end

    describe "the link in the email" do
      let(:token) { readerships(:reader).generate_token_for(:unsubscribe) }

      it "opens a page that changes nothing until its button is pressed, without signing in" do
        get unsubscribe_path(token)
        expect(response.body).to include("Turn off these emails")
        expect(readerships(:reader).reload.emails).to be(true)

        patch unsubscribe_path(token)
        expect(readerships(:reader).reload.emails).to be(false)
        follow_redirect!
        expect(response.body).to include("You won't get emails about new drafts and chapters of The Lighthouse.")
      end

      it "doesn't work once tampered with" do
        get unsubscribe_path("#{token}x")
        expect(response).to have_http_status(:not_found)
        patch unsubscribe_path("#{token}x")
        expect(readerships(:reader).reload.emails).to be(true)
      end
    end
  end
end
