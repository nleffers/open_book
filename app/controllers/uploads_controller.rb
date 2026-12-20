# Only the writer can upload to a project, and see what they've uploaded.
class UploadsController < ApplicationController
  before_action :set_project
  before_action :set_upload, only: %i[ show update ]
  before_action :wait_for_the_last_upload, only: %i[ new create ]

  def new
    @upload = @project.uploads.new
  end

  def create
    @upload = @project.uploads.new(file: uploaded_file, destination: params.dig(:upload, :destination))

    if @upload.save
      redirect_to project_upload_path(@project, @upload)
    else
      render :new, status: :unprocessable_content
    end
  end

  # Says how it's going, or asks which folders to import, until the chapters are saved.
  def show
    return @folders = @upload.folders if @upload.choosing?
    return unless @upload.converted?

    # A Scrivener project can become several drafts, so it goes to the list of them.
    drafts = @upload.scrivener? ? @project : project_draft_path(@project, @project.drafts.last.number)
    redirect_to drafts, notice: "Chapters saved. Readers can't see them until you tick them."
  end

  # The writer chose which folders to import.
  def update
    folder_ids = params.permit(upload: { folder_ids: [] }).dig(:upload, :folder_ids).to_a.compact_blank

    if params[:everything] || folder_ids.any?
      @upload.choose(params[:everything] ? [] : folder_ids)
      redirect_to project_upload_path(@project, @upload)
    else
      redirect_to project_upload_path(@project, @upload), alert: "Tick at least one folder, or make one draft from everything."
    end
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

    # Active Storage would also accept the ID of a file that's already stored, so this only takes a new one.
    def uploaded_file
      file = params.dig(:upload, :file)
      file if file.is_a?(ActionDispatch::Http::UploadedFile)
    end
end
