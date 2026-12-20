# Only the writer can upload to a project, and see what they've uploaded.
class UploadsController < ApplicationController
  rate_limit to: 10, within: 10.minutes, only: :create, by: -> { Current.user.id }, with: -> { redirect_to new_project_upload_path(params[:project_id]), alert: "That's a lot of uploads. Try again in a few minutes." }

  before_action :set_project

  def new
    @upload = @project.uploads.new
  end

  def create
    @upload = @project.uploads.new(file: uploaded_file)

    if @upload.save
      redirect_to project_upload_path(@project, @upload)
    else
      render :new, status: :unprocessable_content
    end
  end

  # While it's converting, says so. After that, the writer reviews how it splits into chapters.
  def show
    @upload = @project.uploads.find(params[:id])
    @split = Split.new(upload: @upload, way: params[:way]) if @upload.converted?
  end

  def destroy
    @project.uploads.converted.find(params[:id]).destroy!
    redirect_to @project, notice: "Upload deleted. Nothing was added."
  end

  private
    def set_project
      @project = Current.user.projects.find(params[:project_id])
    end

    # Active Storage would also accept the ID of a file that's already stored, so this only takes a new one.
    def uploaded_file
      file = params.dig(:upload, :file)
      file if file.is_a?(ActionDispatch::Http::UploadedFile)
    end
end
