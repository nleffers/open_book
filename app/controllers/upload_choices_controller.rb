# The writer choosing which folders and snapshots to import from a Scrivener project they've uploaded.
class UploadChoicesController < ApplicationController
  def create
    project = Current.user.projects.find(params[:project_id])
    upload = project.uploads.find(params[:upload_id])
    version_ids = params.permit(upload: { version_ids: [] }).dig(:upload, :version_ids).to_a.compact_blank

    if version_ids.any?
      upload.choose(version_ids)
      redirect_to project_upload_path(project, upload)
    else
      redirect_to project_upload_path(project, upload), alert: "Tick at least one thing to import."
    end
  end
end
