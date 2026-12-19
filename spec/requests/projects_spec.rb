require "rails_helper"

RSpec.describe "Projects", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships
  let(:novel) { projects(:novel) }

  it "shows the writer every draft, and who each reader is" do
    sign_in_as users(:one)
    get project_path(novel)
    expect(response.body).to include("Draft 1", "Draft 2", "two@example.com", "Quiet Heron")
    expect(response.body).not_to include("three@example.com")
  end

  it "shows a reader the drafts with something to read, and their own pseudonym" do
    sign_in_as users(:two)
    get project_path(novel)
    expect(response.body).to include("The Lighthouse", "Draft 1", "Quiet Heron")
    expect(response.body).not_to include("Draft 2")
  end

  it "doesn't show a reader the writer, the other readers or the rest of the series" do
    novel.readerships.create!(user: users(:four))
    sign_in_as users(:two)
    get project_path(novel)
    expect(response.body).not_to include("one@example.com")
    expect(response.body).not_to include("four@example.com")
    expect(response.body).not_to include(novel.readerships.current.find_by!(user: users(:four)).pseudonym)
    expect(response.body).not_to include("The Harbour")
  end

  it "isn't found by a removed reader or a stranger, like a project that doesn't exist" do
    [ users(:three), users(:four) ].each do |user|
      sign_in_as user
      get project_path(novel)
      expect(response).to have_http_status(:not_found)
    end
    get project_path(0)
    expect(response).to have_http_status(:not_found)
  end

  it "needs sign-in" do
    get project_path(novel)
    expect(response).to redirect_to(new_session_path)
  end
end
