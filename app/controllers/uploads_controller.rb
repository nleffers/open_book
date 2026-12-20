# Only the writer can upload to a project, and see what they've uploaded.
class UploadsController < ApplicationController
  before_action :set_project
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

  # Says how it's going, until the chapters are saved.
  def show
    @upload = @project.uploads.find(params[:id])
    return unless @upload.converted?

    redirect_to project_draft_path(@project, @project.drafts.last.number), notice: "Chapters saved. Readers can't see them until you tick them."
  end

  private
    def set_project
      @project = Current.user.projects.find(params[:project_id])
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
