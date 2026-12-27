# Only the writer can upload to a project, and see what they've uploaded.
class UploadsController < ApplicationController
  before_action :set_project
  before_action :set_upload, only: :show
  before_action :wait_for_the_last_upload, :set_last_draft, only: %i[ new create ]

  def new
    @upload = @project.uploads.new
  end

  def create
    @upload = @project.uploads.new(file: uploaded_file, destination: params.dig(:upload, :destination), form: params.dig(:upload, :form))

    if @upload.save
      redirect_to project_upload_path(@project, @upload)
    else
      render :new, status: :unprocessable_content
    end
  end

  # Says how it's going, or asks what to import (UploadChoicesController), until the chapters are saved.
  def show
    return @folders = @upload.folders if @upload.choosing?
    return unless @upload.converted?

    # A Scrivener project can become several drafts, so it goes to the list of them.
    draft = @project.drafts.last
    redirect_to @upload.scrivener? ? @project : project_draft_path(@project, draft.number), notice: draft.saved_message
  end

  private
    def set_project
      @project = Current.user.projects.find(params[:project_id])
    end

    def set_upload
      @upload = @project.uploads.find(params[:id])
    end

    # A writer can only upload one file at a time.
    def wait_for_the_last_upload
      upload = Upload.unfinished.find_by(project: Current.user.projects)
      redirect_to project_upload_path(upload.project, upload), alert: "Wait for this upload to finish before starting another." if upload
    end

    # The one a Word file can be added to.
    def set_last_draft
      @last_draft = @project.drafts.last
    end

    # Active Storage would also accept the ID of a file that's already stored, so this only takes a new one.
    def uploaded_file
      file = params.dig(:upload, :file)
      file if file.is_a?(ActionDispatch::Http::UploadedFile)
    end
end
