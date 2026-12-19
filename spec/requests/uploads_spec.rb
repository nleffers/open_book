require "rails_helper"

RSpec.describe "Uploads", type: :request do
  fixtures :users, :series, :projects, :readerships

  let(:novel) { projects(:novel) }
  let(:upload) { create_upload }

  it "shows the writer that it's waiting or converting, and keeps checking" do
    sign_in_as users(:one)
    get project_upload_path(novel, upload)
    expect(response.body).to include("Waiting to be converted", 'data-controller="refresh"')

    upload.converting!
    get project_upload_path(novel, upload)
    expect(response.body).to include("Converting", 'data-controller="refresh"')
  end

  it "stops checking once it's converted, and doesn't show the text" do
    upload.convert
    sign_in_as users(:one)
    get project_upload_path(novel, upload)
    expect(response.body).to include("Converted.")
    expect(response.body).not_to include('data-controller="refresh"')
    expect(response.body).not_to include("The lamp went out")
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
