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

  it "changes nothing but the notification settings" do
    sign_in_as user
    patch profile_path, params: { user: { email_notifications: "0", support: "1", name: "Someone Else" } }
    expect(user.reload).to have_attributes(email_notifications: false, support: false, name: "Ben Two")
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
      expect(menu.at_css("button").text).to eq("Sign out")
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
