require "rails_helper"

RSpec.describe "Uploads", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }
  let(:upload) { create_upload }

  def uploaded(content, filename)
    Rack::Test::UploadedFile.new(StringIO.new(content), original_filename: filename)
  end

  describe "uploading a file" do
    before { sign_in_as users(:one) }

    it "starts converting it" do
      get new_project_upload_path(novel)
      expect(response.body).to include("Start a new draft", "Add to draft 2")
      expect {
        post project_uploads_path(novel), params: { upload: { file: uploaded(word_file("The lamp went out."), "book.docx"), destination: "current" } }
      }.to change(novel.uploads, :count).by(1).and have_enqueued_job(ConvertUploadJob).with(an_instance_of(Upload), "current", unit: "chapter")
      expect(response).to redirect_to(project_upload_path(novel, novel.uploads.last))

      get project_path(novel)
      expect(response.body).to include("An upload is being converted")
    end

    it "says what's wrong with a file it can't take" do
      post project_uploads_path(novel), params: { upload: { file: uploaded("%PDF-1.7", "book.pdf") } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("must be Word (.docx) or a zipped Scrivener project")
    end

    it "says when it needs to know what's in a Word file" do
      post project_uploads_path(novel), params: { upload: { file: uploaded(word_file("Text."), "book.docx"), destination: "new" } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Choose what you&#39;re uploading")
    end

    it "doesn't ask about drafts when there aren't any" do
      project = Project.create!(writer: users(:one), title: "The Crossing")
      get new_project_upload_path(project)
      expect(response.body).not_to include("Start a new draft")
      post project_uploads_path(project), params: { upload: { file: uploaded(word_file("Text."), "book.docx"), form: "Poems" } }
      expect(response).to redirect_to(project_upload_path(project, project.uploads.last))
    end

    it "waits for the last upload to finish before taking another" do
      upload
      get new_project_upload_path(projects(:sequel))
      expect(response).to redirect_to(project_upload_path(novel, upload))
      expect {
        post project_uploads_path(novel), params: { upload: { file: uploaded(word_file("Text."), "book.docx"), destination: "new" } }
      }.not_to change(Upload, :count)

      upload.convert("new")
      get new_project_upload_path(novel)
      expect(response).to have_http_status(:ok)
    end

    it "only takes a file, not nothing or the ID of one that's stored" do
      stored = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(word_file("Text.")), filename: "book.docx")
      [ {}, { upload: { file: "" } }, { upload: { file: stored.signed_id } } ].each do |params|
        expect { post project_uploads_path(novel), params: }.not_to change(Upload, :count)
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    it "isn't possible for a reader or a stranger" do
      sign_in_as users(:two)
      get project_path(novel).tap { upload }
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("Upload a manuscript")
      expect(response.body).not_to include("An upload is being converted")

      [ users(:two), users(:four) ].each do |user|
        sign_in_as user
        get new_project_upload_path(novel)
        expect(response).to have_http_status(:not_found)
        post project_uploads_path(novel), params: { upload: { file: uploaded(word_file("Mine"), "book.docx") } }
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  it "shows the writer that it's waiting or converting, and keeps checking" do
    sign_in_as users(:one)
    get project_upload_path(novel, upload)
    expect(response.body).to include("Waiting to be converted", 'data-controller="refresh"')

    upload.converting!
    get project_upload_path(novel, upload)
    expect(response.body).to include("Converting", 'data-controller="refresh"')
  end

  it "goes to the draft once the chapters are saved" do
    upload.convert("new")
    sign_in_as users(:one)
    get project_upload_path(novel, upload)
    expect(response).to redirect_to(project_draft_path(novel, 3))
    follow_redirect!
    expect(response.body).to include("Chapters saved.", "Draft 3")
  end

  describe "choosing what to import from a Scrivener project" do
    let(:upload) do
      create_scrivener_upload([ "First try", [ [ "Chapter A", [ [ "1", "Old." ] ] ] ] ], [ "Second try", [ [ "Chapter B", [ [ "2", "New." ] ] ] ] ],
        snapshots: { "1" => [ [ "Draft &lt;1>", "2024-04-08 04:13:57 -0600", "Older." ] ] })
    end

    before do
      upload.convert("new")
      sign_in_as users(:one)
    end

    it "lists the folders and snapshots, then converts the ticked ones" do
      get project_path(novel)
      expect(response.body).to include("Choose what to import from your upload")
      get project_upload_path(novel, upload)
      page = Nokogiri::HTML5(response.body)
      expect(page.css("legend").map(&:text)).to eq([ "Everything in My book", "First try", "Second try" ])
      expect(page.css("fieldset label").map(&:text)).to eq([ *[ "“Draft <1>” snapshots (1 scene)", "Current text" ] * 2, "Current text" ])

      expect {
        post page.at_css("form:has(fieldset)")["action"], params: { upload: { version_ids: [ "ID-First try:0", "ID-Second try:current" ] } }
      }.to have_enqueued_job(ConvertUploadJob).with(upload, "new", [ "ID-First try:0", "ID-Second try:current" ])
      expect(response).to redirect_to(project_upload_path(novel, upload))
    end

    it "needs something ticked" do
      [ {}, { upload: "x" }, { upload: { version_ids: [ "" ] } } ].each do |params|
        expect { post project_upload_choice_path(novel, upload), params: }.not_to have_enqueued_job(ConvertUploadJob)
      end
      follow_redirect!
      expect(response.body).to include("Tick at least one thing to import.")
      expect(upload.reload).to be_choosing
    end

    it "goes to the project once the drafts are saved" do
      upload.convert("new", [ "ID-First try:current", "ID-Second try:current" ])
      get project_upload_path(novel, upload)
      expect(response).to redirect_to(project_path(novel))
      follow_redirect!
      expect(response.body).to include("Chapters saved.", "Draft 3", "Draft 4")
    end

    it "isn't possible for a reader or a stranger" do
      [ users(:two), users(:four) ].each do |user|
        sign_in_as user
        post project_upload_choice_path(novel, upload), params: { upload: { version_ids: [ "DRAFT:current" ] } }
        expect(response).to have_http_status(:not_found)
      end
      expect(upload.reload).to be_choosing
    end
  end

  it "says why it failed" do
    upload.fail_with("too_long")
    sign_in_as users(:one)
    get project_upload_path(novel, upload)
    expect(response.body).to include("took too long to convert")
    expect(response.body).not_to include('data-controller="refresh"')
  end

  it "isn't found by a reader or a stranger, or through another project" do
    [ [ users(:two), novel ], [ users(:four), novel ], [ users(:one), projects(:sequel) ] ].each do |user, project|
      sign_in_as user
      get project_upload_path(project, upload)
      expect(response).to have_http_status(:not_found)
      post project_upload_choice_path(project, upload), params: { upload: { version_ids: [ "DRAFT:current" ] } }
      expect(response).to have_http_status(:not_found)
    end
  end

  it "needs sign-in" do
    get project_upload_path(novel, upload)
    expect(response).to redirect_to(new_session_path)
  end

  it "has no public upload address" do
    post "/rails/active_storage/direct_uploads", params: { blob: { filename: "a.txt", byte_size: 1, checksum: "x" } }
    expect(response).to have_http_status(:not_found)
  end
end
