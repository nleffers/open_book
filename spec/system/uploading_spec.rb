require "rails_helper"

RSpec.describe "Uploading a manuscript", type: :system do
  fixtures :users, :series, :projects, :drafts, :chapters

  let(:novel) { projects(:novel) }

  before do
    visit new_session_path
    fill_in "email_address", with: users(:one).email_address
    fill_in "password", with: "plum-harbour-kettle-8317"
    click_button "Sign in"
    expect(page).to have_css("h1", text: "My projects").or have_css(".bookshelf")
    visit new_project_upload_path(novel)
  end

  def choose_file(name, content)
    path = Rails.root.join("tmp", name)
    path.binwrite(content)
    attach_file "Your file", path
  ensure
    path.delete
  end

  it "asks what a Word file is, only if it starts a draft, and never about a Scrivener project" do
    expect(page).to have_no_select("What are you uploading?")

    attach_file "Your file", file_fixture("manuscript.docx")
    expect(page).to have_select("What are you uploading?", selected: "Choose one")
    choose "Add to draft 2"
    expect(page).to have_no_select("What are you uploading?")
    choose "Start a new draft"
    expect(page).to have_select("What are you uploading?")

    choose_file "book.scriv.zip", scrivener_file([ "One", "Rain." ])
    expect(page).to have_no_select("What are you uploading?")
  end

  it "won't send a Word file until that's chosen, and then says what its chapters are called" do
    attach_file "Your file", file_fixture("manuscript.docx")
    choose "Start a new draft"
    click_button "Upload"
    expect(page).to have_css("h1", text: "Upload a manuscript")

    select "Short story", from: "What are you uploading?"
    click_button "Upload"
    expect(page).to have_css("h1", text: "Your upload")
    perform_enqueued_jobs
    visit project_upload_path(novel, novel.uploads.last)
    expect(page).to have_text("Scenes saved. Readers can't see them until you tick them.")
    expect(page).to have_text("Readers can see the scenes you tick.")
  end
end
