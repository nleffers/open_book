require "rails_helper"

RSpec.describe "The profile page", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:user) { users(:two) }

  def html = Nokogiri::HTML5(response.body)

  it "is only for people who are signed in" do
    get profile_path
    expect(response).to redirect_to(new_session_path)
    patch profile_path, params: { user: { email_notifications: "0" } }
    expect(response).to redirect_to(new_session_path)
  end

  it "shows your own details, with both kinds of notification on to begin with" do
    user.update!(pen_name: "B. Two")
    sign_in_as user
    get profile_path
    expect(html.css("dd").map(&:text)).to eq([ "Ben Two", "B. Two", "two@example.com" ])
    expect(html.css("main input[type=checkbox]").map { |box| [ box["id"], box.key?("checked") ] })
      .to eq([ [ "user_email_notifications", true ], [ "user_in_app_notifications", true ] ])
  end

  it "turns each kind of notification on or off" do
    sign_in_as user
    patch profile_path, params: { user: { email_notifications: "0", in_app_notifications: "1" } }
    expect(response).to redirect_to(profile_path)
    expect(user.reload).to have_attributes(email_notifications: false, in_app_notifications: true)

    patch profile_path, params: { user: { email_notifications: "1", in_app_notifications: "0" } }
    expect(user.reload).to have_attributes(email_notifications: true, in_app_notifications: false)
  end

  describe "colors" do
    def color_scheme = html.at_css("meta[name=color-scheme]")["content"]

    it "follow the device until you choose light or dark, on every page" do
      get new_session_path
      expect(color_scheme).to eq("light dark")

      sign_in_as user
      get profile_path
      expect(color_scheme).to eq("light dark")
      expect(html.at_css("input[type=radio][checked]")["value"]).to eq("light dark")

      patch profile_path, params: { user: { color_scheme: "dark" } }
      expect(response).to redirect_to(profile_path)
      # The second one can be seen without signing in.
      [ root_path, new_ticket_path ].each do |path|
        get path
        expect(color_scheme).to eq("dark")
      end
    end

    it "are saved from the header without leaving the page" do
      sign_in_as user
      get root_path
      expect(html.css("header .color-toggle form").map { |form| [ form["action"], form.at_css("button").text, form.at_css("input[name='user[color_scheme]']")["value"] ] })
        .to eq([ [ "/profile", "Dark mode", "dark" ], [ "/profile", "Light mode", "light" ] ])
      patch profile_path(format: :json), params: { user: { color_scheme: "dark" } }
      expect(response).to have_http_status(:no_content)
      expect(user.reload.color_scheme).to eq("dark")
    end

    it "can't be saved in the demo, so it has no toggle" do
      user.update!(demo: true)
      sign_in_as user
      get root_path
      expect(html.at_css(".color-toggle")).to be_nil
    end

    it "can only be one of the three" do
      sign_in_as user
      patch profile_path, params: { user: { color_scheme: "pink" } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(user.reload.color_scheme).to eq("light dark")
    end
  end

  describe "text size" do
    def text_size = html.at_css("body")["data-text-size"]

    it "is normal until you choose another in the header, which every page then has" do
      get new_session_path
      expect(text_size).to eq("normal")

      sign_in_as user
      get root_path
      expect(text_size).to eq("normal")
      expect(html.css("header [data-controller=text-size] form").map { |form| [ form["action"], form.at_css("button")["aria-label"], form.at_css("input[name='user[text_size]']")["value"] ] })
        .to eq([ [ "/profile", "Small", "small" ], [ "/profile", "Normal", "normal" ], [ "/profile", "Large", "large" ] ])

      patch profile_path(format: :json), params: { user: { text_size: "large" } }
      expect(response).to have_http_status(:no_content)
      # The second one can be seen without signing in.
      [ root_path, new_ticket_path ].each do |path|
        get path
        expect(text_size).to eq("large")
        expect(html.css("header button[aria-pressed=true]").map { |button| button["aria-label"] }).to eq([ "Large" ])
      end
    end

    it "can't be saved in the demo, so the header doesn't have it" do
      user.update!(demo: true)
      sign_in_as user
      get root_path
      expect(html.at_css("[data-controller=text-size]")).to be_nil
    end

    it "can only be one of the three" do
      sign_in_as user
      patch profile_path, params: { user: { text_size: "huge" } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(user.reload.text_size).to eq("normal")
    end
  end

  it "can't make you a support account, or change your email address without confirming the new one" do
    sign_in_as user
    patch profile_path, params: { user: { name: "Ben", support: "1", email_address: "new@example.com" } }
    expect(user.reload).to have_attributes(name: "Ben", support: false, email_address: "two@example.com")
  end

  describe "changing your name and pen name" do
    before { sign_in_as user }

    it "saves them without asking for a password" do
      get edit_profile_path
      expect(html.at_css("input[name='user[name]']")["value"]).to eq("Ben Two")

      patch profile_path, params: { user: { name: "Benjamin Two", pen_name: "B. Two" } }
      expect(response).to redirect_to(profile_path)
      expect(user.reload).to have_attributes(name: "Benjamin Two", pen_name: "B. Two")

      patch profile_path, params: { user: { name: "Benjamin Two", pen_name: "" } }
      expect(user.reload.pen_name).to be_nil
    end

    it "needs a name, and keeps the old one in the header when it's refused" do
      patch profile_path, params: { user: { name: " ", pen_name: "" } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Name can&#39;t be blank")
      expect(html.at_css("header summary").text.strip).to eq("Ben Two")
    end
  end

  describe "changing how you sign in" do
    let(:current) { "plum-harbour-kettle-8317" }
    let(:new_password) { "a brand new long password" }

    before { sign_in_as user }

    def save(**fields)
      patch profile_path, params: { user: { unconfirmed_email_address: "", password: "", password_confirmation: "", password_challenge: current, **fields } }
    end

    it "changes the password, and signs out everywhere else, which stops live updates there" do
      here = user.sessions.last
      user.sessions.create!
      expect { save password: new_password, password_confirmation: new_password }.to have_enqueued_job(DisconnectJob).with(user)
      expect(response).to redirect_to(profile_path)
      expect(user.reload.authenticate(new_password)).to be_truthy
      expect(user.sessions).to eq([ here ])
    end

    it "sends a link to a new address, and keeps using the old one until it's confirmed" do
      user.sessions.create!
      expect { save unconfirmed_email_address: " New@Example.com " }.to have_enqueued_mail(EmailAddressesMailer, :confirm).with(user)
      expect(user.reload).to have_attributes(email_address: "two@example.com", unconfirmed_email_address: "new@example.com")
      expect(user.authenticate(current)).to be_truthy
      expect(user.sessions.count).to eq(2)

      get profile_path
      expect(html.at_css("main").text).to include("To change it to new@example.com, open the link we sent there.")
    end

    it "sends the link again when the same address is saved again, and forgets it when it's cleared" do
      save unconfirmed_email_address: "new@example.com"
      expect { save unconfirmed_email_address: "new@example.com" }.to have_enqueued_mail(EmailAddressesMailer, :confirm)
      expect { save }.not_to have_enqueued_mail
      expect(user.reload.unconfirmed_email_address).to be_nil
    end

    it "doesn't fill in an address that's waiting, so changing only the password cancels it" do
      user.update!(unconfirmed_email_address: "new@example.com")
      get edit_profile_path
      expect(html.at_css("input[name='user[unconfirmed_email_address]']")["value"]).to be_nil

      expect { save password: new_password, password_confirmation: new_password }.not_to have_enqueued_mail
      expect(user.reload.unconfirmed_email_address).to be_nil
    end

    it "doesn't need a new password, so the address can be changed by itself" do
      sign_in_as user
      get edit_profile_path
      expect(html.css("input[required][type=password]").map { |field| field["name"] }).to eq([ "user[password_challenge]" ] * 2)
    end

    it "keeps what was typed when it's refused" do
      save unconfirmed_email_address: "new@example.com", password_challenge: "the wrong password"
      expect(html.at_css("input[name='user[unconfirmed_email_address]']")["value"]).to eq("new@example.com")
    end

    it "refuses an address that isn't one, or that has an account" do
      { "not an address" => "New email address is invalid", "one@example.com" => "New email address has already been taken" }.each do |address, reason|
        expect { save unconfirmed_email_address: address }.not_to have_enqueued_mail
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include(reason)
      end
    end

    it "keeps the rules for new passwords" do
      save password: "too short", password_confirmation: "too short"
      expect(response.body).to include("Password is too short (minimum is 15 characters)")
      save password: new_password, password_confirmation: "something else entirely"
      expect(response.body).to include("doesn&#39;t match")
      expect(user.reload.authenticate(current)).to be_truthy
    end

    it "needs the current password, even if the form is sent without that field" do
      changes = [ { password: new_password, password_confirmation: new_password }, { unconfirmed_email_address: "new@example.com" } ]
      changes.product([ { password_challenge: "the wrong password" }, { password_challenge: "" }, {} ]).each do |change, challenge|
        expect { patch profile_path, params: { user: { **change, **challenge } } }.not_to have_enqueued_mail
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Current password is invalid")
      end
      expect(user.reload).to have_attributes(unconfirmed_email_address: nil)
      expect(user.authenticate(current)).to be_truthy
    end
  end

  describe "deleting your account" do
    include ActiveJob::TestHelper

    let(:current) { "plum-harbour-kettle-8317" }

    def delete_account(password) = delete(profile_path, params: { user: { password_challenge: password } })

    it "says what goes and what stays, and asks for the password" do
      sign_in_as user
      get edit_profile_path
      section = html.css("section").last
      expect(section.text).to include("can't be undone")
      expect(section.at_css("label")["for"]).to eq(section.at_css("input[type=password]")["id"])
      expect(html.css("[id]").map { |element| element["id"] }).to match_array(html.css("[id]").map { |element| element["id"] }.uniq)
    end

    it "signs you out everywhere, and deletes the account" do
      sign_in_as user
      user.sessions.create!
      expect { delete_account current }.to have_enqueued_job(DeleteAccountJob).with(user)
      expect(response).to redirect_to(new_session_path)
      expect(user.sessions.reload).to be_empty
      follow_redirect!
      expect(response.body).to include("Your account is being deleted.")
      get profile_path
      expect(response).to redirect_to(new_session_path)

      perform_enqueued_jobs
      expect(User.exists?(user.id)).to be(false)
    end

    it "needs the current password" do
      sign_in_as user
      [ "the wrong password", "" ].each do |password|
        expect { delete_account password }.not_to have_enqueued_job
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("stopped your account from being deleted", "Current password is invalid")
      end
      expect { delete profile_path }.not_to have_enqueued_job
      expect(user.sessions.count).to eq(1)
    end

    it "is only for people who are signed in, and not for the demo or support" do
      expect { delete_account current }.not_to have_enqueued_job
      expect(response).to redirect_to(new_session_path)

      user.update!(demo: true)
      [ user, users(:support) ].each do |account|
        sign_in_as account
        expect { delete_account current }.not_to have_enqueued_job
      end
    end
  end

  it "stops too many tries at the current password, but not changes that don't need it" do
    sign_in_as user
    allow(ProfilesController.cache_store).to receive(:increment).and_return(11)
    patch profile_path, params: { user: { color_scheme: "dark" } }
    expect(user.reload.color_scheme).to eq("dark")

    patch profile_path, params: { user: { password: "a brand new long password", password_challenge: "a guess" } }
    expect(flash[:alert]).to eq("Try again later.")
    delete profile_path, params: { user: { password_challenge: "a guess" } }
    expect(flash[:alert]).to eq("Try again later.")
  end

  it "can be seen in the demo, but not changed" do
    user.update!(demo: true)
    sign_in_as user
    get profile_path
    expect(response).to have_http_status(:ok)
    expect { patch profile_path, params: { user: { email_notifications: "0" } } }.not_to change { user.reload.email_notifications }
  end

  describe "the menu in the header" do
    def menu = html.at_css("header details")

    it "has your name on it, and leads to your profile and signing out" do
      sign_in_as user
      get root_path
      expect(menu.at_css("summary").text.strip).to eq("Ben Two")
      expect(menu.at_css("a")["href"]).to eq("/profile")
      expect(menu.css("button").last.text).to eq("Sign out")
      expect(html.at_css("header").text).not_to include("two@example.com")
    end

    it "has no profile for a support account, which is kept to the support pages" do
      sign_in_as users(:support)
      get support_tickets_path
      expect(menu.at_css("button").text).to eq("Sign out")
      expect(menu.at_css("a")).to be_nil
      get profile_path
      expect(response).to redirect_to(support_root_path)
    end
  end
end
