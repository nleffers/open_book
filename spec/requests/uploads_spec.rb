require "rails_helper"

RSpec.describe "Uploads", type: :request do
  fixtures :users, :series, :projects, :readerships

  let(:novel) { projects(:novel) }
  let(:upload) { create_upload }
  let(:book) { create_upload("Chapter 1\n\nThe lamp went out.\n\nChapter 2\n\nShe climbed.").tap(&:convert) }

  def page = Nokogiri::HTML5(response.body)

  def uploaded(content, filename)
    Rack::Test::UploadedFile.new(StringIO.new(content), original_filename: filename)
  end

  describe "uploading a file" do
    before { sign_in_as users(:one) }

    it "starts converting it" do
      get new_project_upload_path(novel)
      expect(response).to have_http_status(:ok)
      expect {
        post project_uploads_path(novel), params: { upload: { file: uploaded("The lamp went out.", "book.txt") } }
      }.to change(novel.uploads, :count).by(1).and have_enqueued_job(ConvertUploadJob)
      expect(response).to redirect_to(project_upload_path(novel, novel.uploads.last))

      get project_path(novel)
      expect(response.body).to include("An upload is being converted")
    end

    it "says what's wrong with a file it can't take" do
      post project_uploads_path(novel), params: { upload: { file: uploaded("%PDF-1.7", "book.pdf") } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("must be Word (.docx), Markdown (.md) or plain text (.txt)")
    end

    it "only takes a file, not nothing or the ID of one that's stored" do
      [ {}, { upload: { file: "" } }, { upload: { file: upload.file.blob.signed_id } } ].each do |params|
        expect { post project_uploads_path(novel), params: }.not_to change(Upload, :count)
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    it "isn't possible for a reader or a stranger" do
      sign_in_as users(:two)
      get project_path(novel).tap { book }
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("Upload a manuscript")
      expect(response.body).not_to include("Review your upload")

      [ users(:two), users(:four) ].each do |user|
        sign_in_as user
        get new_project_upload_path(novel)
        expect(response).to have_http_status(:not_found)
        post project_uploads_path(novel), params: { upload: { file: uploaded("Mine", "book.txt") } }
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  it "can be cancelled once it's converted, which adds nothing" do
    sign_in_as users(:one)
    get project_path(novel).tap { book }
    expect(response.body).to include("Review your upload")
    expect { delete project_upload_path(novel, book) }.not_to change(Chapter, :count)
    expect(response).to redirect_to(project_path(novel))
    expect(Upload.where(id: book.id)).to be_empty

    delete project_upload_path(novel, upload)
    expect(response).to have_http_status(:not_found)
  end


  it "shows the writer that it's waiting or converting, and keeps checking" do
    sign_in_as users(:one)
    get project_upload_path(novel, upload)
    expect(response.body).to include("Waiting to be converted", 'data-controller="refresh"')

    upload.converting!
    get project_upload_path(novel, upload)
    expect(response.body).to include("Converting", 'data-controller="refresh"')
  end

  it "stops checking once it's converted, and shows how it splits" do
    sign_in_as users(:one)
    get project_upload_path(novel, book)
    expect(response.body).not_to include('data-controller="refresh"')
    expect(page.css("main li label").map(&:text)).to eq([ "Chapter 1", "Chapter 2" ])
    expect(response.body).to include("The lamp went out.", "Lines like “Chapter 1” (2 chapters)", "Don&#39;t split it (1 chapter)")
    expect(response.body).not_to include("Before the first chapter")
  end

  it "can show another way to split it, and ignores one that doesn't exist" do
    sign_in_as users(:one)
    get project_upload_path(novel, book, way: "whole")
    expect(page.css("main li label").map(&:text)).to eq([ "The whole file" ])
    get project_upload_path(novel, book, way: "h9")
    expect(page.css("main li label").map(&:text)).to eq([ "Chapter 1", "Chapter 2" ])
  end

  it "escapes titles and opening words" do
    upload = create_upload("Chapter 1: <script>alert(1)</script>\n\n<b>Bold</b>").tap(&:convert)
    sign_in_as users(:one)
    get project_upload_path(novel, upload)
    expect(response.body).to include("&lt;script&gt;", "&lt;b&gt;Bold")
    expect(page.css("main script, main b")).to be_empty
  end

  it "says why it failed" do
    upload.fail_with("too_long")
    sign_in_as users(:one)
    get project_upload_path(novel, upload)
    expect(response.body).to include("took too long to convert")
    expect(response.body).not_to include('data-controller="refresh"')
  end

  it "isn't found by a reader or a stranger, or through another project" do
    [ users(:two), users(:four) ].each do |user|
      sign_in_as user
      get project_upload_path(novel, upload)
      expect(response).to have_http_status(:not_found)
      delete project_upload_path(novel, book)
      expect(response).to have_http_status(:not_found)
    end

    sign_in_as users(:one)
    get project_upload_path(projects(:sequel), upload)
    expect(response).to have_http_status(:not_found)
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
