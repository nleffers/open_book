class ProjectsController < ApplicationController
  def show
    @project = Project.visible_to(Current.user).find(params[:id])
    @drafts = @project.drafts.visible_to(Current.user)

    if @project.writer == Current.user
      @readerships = @project.readerships.current.includes(:user).order(:created_at)
    else
      @readership = Current.user.current_readerships.find_by!(project: @project)
    end
  end
end
