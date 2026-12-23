require "rails_helper"

RSpec.describe "Deleting a project or a series", type: :system do
  include ActiveJob::TestHelper
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  before do
    visit new_session_path
    fill_in "email_address", with: "one@example.com"
    fill_in "password", with: "plum-harbour-kettle-8317"
    click_button "Sign in"
    expect(page).to have_css("header summary", text: "Ada One")
  end

  it "asks before deleting a project, and keeps it if the answer is no" do
    visit edit_project_path(projects(:novel))
    dismiss_confirm(/Delete The Lighthouse\?/) { click_button "Delete project" }
    expect(page).to have_css("h1", text: "Edit project")

    accept_confirm { click_button "Delete project" }
    expect(page).to have_text("The Lighthouse is being deleted.")
    perform_enqueued_jobs(only: DeleteProjectJob)
    visit root_path
    expect(page).to have_link("The Harbour").and have_no_link("The Lighthouse")
  end

  it "asks before deleting a series, and keeps its books" do
    visit series_path(series(:saga))
    click_on "Edit series"
    accept_confirm(/Delete The Salt Road\? Its books are kept/) { click_button "Delete series" }
    expect(page).to have_text("Deleted The Salt Road.").and have_link("The Lighthouse")
  end
end
