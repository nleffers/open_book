class UploadsController < ApplicationController
  def show
    @project = Current.user.projects.find(params[:project_id])
    @upload = @project.uploads.find(params[:id])
  end
end
