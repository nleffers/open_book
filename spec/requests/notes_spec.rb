require "rails_helper"

RSpec.describe "Draft notes", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }
  # Draft 1 has a chapter readers can see, so it's already shared.
  let(:draft) { drafts(:first) }

  def save_notes(notes)
    patch project_draft_notes_path(novel, draft.number), params: { draft: { notes: } }
  end

  it "lets the writer write them, and change them after readers can see the draft" do
    sign_in_as users(:one)
    get edit_project_draft_notes_path(novel, draft.number)
    expect(response.body).to include("Notes (optional)")

    save_notes "New ending.\nDoes it land?"
    expect(response).to redirect_to(project_draft_path(novel, draft.number))
    expect(draft.reload.notes).to eq("New ending.\nDoes it land?")

    save_notes ""
    expect(draft.reload.notes).to eq("")
  end

  it "shows them to readers at the top of the draft, without a way to change them" do
    draft.update!(notes: "New ending.\nDoes it land?")
    sign_in_as users(:two)
    get project_draft_path(novel, draft.number)

    section = Nokogiri::HTML5(response.body).at_css("main section")
    expect(section.at_css("h2").text).to eq("Notes")
    expect(section.at_css("p").text).to eq("New ending.\nDoes it land?")
    expect(response.body).not_to include("Edit notes")
  end

  it "shows nothing when there are none" do
    draft.update!(notes: "")
    sign_in_as users(:two)
    get project_draft_path(novel, draft.number)
    expect(Nokogiri::HTML5(response.body).at_css("main section")).to be_nil
  end

  it "shows the writer a way to change them" do
    sign_in_as users(:one)
    get project_draft_path(novel, draft.number)
    expect(response.body).to include("Edit notes")
  end

  it "turns away notes that aren't a set of fields" do
    sign_in_as users(:one)
    patch project_draft_notes_path(novel, draft.number), params: { draft: "New ending." }
    expect(response).to have_http_status(:bad_request)
  end

  describe "anyone but the writer" do
    it "can't change them, whether a reader, a removed reader or a stranger" do
      [ users(:two), users(:three), users(:four) ].each do |user|
        sign_in_as user
        get edit_project_draft_notes_path(novel, draft.number)
        expect(response).to have_http_status(:not_found)
        save_notes "Changed"
        expect(response).to have_http_status(:not_found)
      end
      expect(draft.reload.notes).to be_nil
    end

    it "is sent to sign in when signed out" do
      save_notes "Changed"
      expect(response).to redirect_to(new_session_path)
      expect(draft.reload.notes).to be_nil
    end
  end
end
