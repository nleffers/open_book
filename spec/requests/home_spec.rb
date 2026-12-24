require "rails_helper"

RSpec.describe "Pages that need sign-in", type: :request do
  fixtures :users, :series, :projects, :readerships

  it "sends a signed-out visitor to sign in" do
    get root_path
    expect(response).to redirect_to(new_session_path)
  end

  it "returns there after signing in" do
    get root_path
    sign_in_as users(:one)
    expect(response).to redirect_to(root_url)
  end

  it "shows the home page when signed in" do
    sign_in_as users(:one)
    get root_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Ada One", "Sign out")
  end

  it "lists the projects you write and the ones you can read" do
    sign_in_as users(:one)
    get root_path
    expect(response.body).to include("The Lighthouse", "The Harbour", "The Salt Road", "Nobody has shared a project with you yet.")

    sign_in_as users(:two)
    get root_path
    expect(response.body).to include("The Lighthouse", "You haven&#39;t written any projects yet.")
    expect(response.body).not_to include("The Harbour")
    expect(response.body).not_to include("The Salt Road")
  end

  it "puts each project's title, description and writer's pen name on its cover" do
    users(:one).update!(pen_name: "A. Keeper")
    sign_in_as users(:two)
    get root_path
    expect(Nokogiri::HTML5(response.body).css(".book-front").map { |front| front.css("span").map(&:text) }).to eq([ [ "The Lighthouse", "A keeper finds a letter addressed to her.", "A. Keeper" ] ])
  end

  it "doesn't list a project you've been removed from" do
    sign_in_as users(:three)
    get root_path
    expect(response.body).not_to include("The Lighthouse")
  end
end
