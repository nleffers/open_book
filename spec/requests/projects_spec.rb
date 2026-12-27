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

  it "shows a reader the writer's pen name, or their name without one" do
    sign_in_as users(:two)
    get project_path(novel)
    expect(response.body).to include("by Ada One")
    users(:one).update!(pen_name: "A. Keeper")
    get project_path(novel)
    expect(response.body).to include("by A. Keeper")
  end

  it "keeps the line breaks in its description" do
    novel.update!(description: "A keeper finds a letter.\n\nIt's addressed to her.")
    sign_in_as users(:two)
    get project_path(novel)
    expect(Nokogiri::HTML5(response.body).at_css("main p.whitespace-pre-line").text).to eq("A keeper finds a letter.\n\nIt's addressed to her.")
  end

  it "says which of the writer's invites have expired" do
    novel.invitations.create!(email_address: "old@example.com").update_columns(updated_at: 8.days.ago)
    novel.invitations.create!(email_address: "new@example.com").update_columns(updated_at: 6.days.ago)
    sign_in_as users(:one)
    get project_path(novel)
    invites = Nokogiri::HTML5(response.body).css("#readers li span").map(&:text).grep(/sent/)
    expect(invites).to eq([ "old@example.com, sent 8 days ago (expired)", "new@example.com, sent 6 days ago" ])
  end

  it "shows a reader the books in the series they can open, in order, without a hint of any others" do
    create = ->(title, position) { Project.create!(writer: users(:one), title:, series: series(:saga), series_position: position) }
    create.("The Secret Book", 3)
    prequel = create.("The Keeper", 4)
    sign_in_as users(:two)
    get project_path(novel)
    expect(response.body).not_to include("In this series")

    [ projects(:sequel), prequel ].each { |book| book.readerships.create!(user: users(:two)) }
    get project_path(prequel)
    books = Nokogiri::HTML5(response.body).xpath("//section[h2='In this series']//li").map { |item| item.text.strip }
    expect(books).to eq([ "The Lighthouse", "The Harbour", "The Keeper" ])
    expect(response.body).not_to include("The Secret Book")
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

  describe "creating one" do
    before { sign_in_as users(:one) }

    it "makes the person who created it the writer" do
      post projects_path, params: { project: { title: "The Crossing", description: "Two sisters and a ferry.", series_id: "" } }
      project = users(:one).projects.find_by!(title: "The Crossing")
      expect(response).to redirect_to(project_path(project))
      expect(project).to have_attributes(description: "Two sisters and a ferry.", series: nil)
    end

    it "needs a title" do
      get new_project_path
      expect(response).to have_http_status(:ok)
      expect { post projects_path, params: { project: { title: "", description: "", series_id: "" } } }.not_to change(Project, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Title can&#39;t be blank")
      expect(Nokogiri::HTML5(response.body).css("#project_series_id option").map(&:text)).to eq([ "Not in a series", "The Salt Road" ])
    end

    it "can't be given to another writer" do
      post projects_path, params: { project: { title: "The Crossing", writer_id: users(:two).id } }
      expect(Project.find_by!(title: "The Crossing").writer).to eq(users(:one))
    end
  end

  describe "editing one" do
    it "has no pen name of its own" do
      sign_in_as users(:one)
      get edit_project_path(novel)
      expect(response.body).not_to include("Pen name")
    end

    it "lets the writer change its title, description and series" do
      sign_in_as users(:one)
      get edit_project_path(novel)
      expect(response.body).to include("The Lighthouse", "The Salt Road")
      patch project_path(novel), params: { project: { title: "The Keeper", description: "", series_id: "" } }
      expect(response).to redirect_to(project_path(novel))
      expect(novel.reload).to have_attributes(title: "The Keeper", description: "", series: nil)
    end

    it "has a link back to the project, with the title it still has if a new one is refused" do
      sign_in_as users(:one)
      back = -> { Nokogiri::HTML5(response.body).at_css("main a[href='#{project_path(novel)}']").text }
      get edit_project_path(novel)
      expect(back.()).to eq("The Lighthouse")
      patch project_path(novel), params: { project: { title: "" } }
      expect(back.()).to eq("The Lighthouse")
    end

    it "refuses another writer's series" do
      other = Series.create!(writer: users(:two), title: "Not yours")
      sign_in_as users(:one)
      get edit_project_path(novel)
      expect(response.body).not_to include("Not yours")
      patch project_path(novel), params: { project: { series_id: other.id } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(novel.reload.series).to eq(series(:saga))
    end

    it "isn't found by a reader or a stranger, who don't see a link to it either" do
      sign_in_as users(:two)
      get project_path(novel)
      expect(response.body).not_to include("Edit project")
      expect(response.body).not_to include("The Salt Road")

      [ users(:two), users(:four) ].each do |user|
        sign_in_as user
        get edit_project_path(novel)
        expect(response).to have_http_status(:not_found)
        patch project_path(novel), params: { project: { title: "Mine now" } }
        expect(response).to have_http_status(:not_found)
      end
      expect(novel.reload.title).to eq("The Lighthouse")
    end
  end

  describe "deleting one" do
    it "is for its writer, who goes back to their projects" do
      sign_in_as users(:one)
      expect { delete project_path(novel) }.to have_enqueued_job(DeleteProjectJob).with(novel)
      expect(response).to redirect_to(root_path)
      expect(flash[:notice]).to eq("The Lighthouse is being deleted.")
    end

    it "asks first, with the saved title even if a new one was refused" do
      sign_in_as users(:one)
      patch project_path(novel), params: { project: { title: "" } }
      expect(Nokogiri::HTML5(response.body).at_css("form[data-turbo-confirm]")["data-turbo-confirm"]).to start_with("Delete The Lighthouse?")
    end

    it "isn't possible for a reader, a stranger, support, the demo or someone signed out" do
      expect { delete project_path(novel) }.not_to have_enqueued_job
      [ users(:two), users(:four) ].each do |user|
        sign_in_as user
        expect { delete project_path(novel) }.not_to have_enqueued_job
        expect(response).to have_http_status(:not_found)
      end
      users(:one).update!(demo: true)
      [ users(:support), users(:one) ].each do |user|
        sign_in_as user
        expect { delete project_path(novel) }.not_to have_enqueued_job
        expect(response).to have_http_status(:redirect)
      end
    end
  end
end
