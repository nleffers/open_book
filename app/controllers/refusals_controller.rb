# The writer turning down an appeal. The ban stays.
class RefusalsController < ApplicationController
  def create
    project = Current.user.projects.find(params[:project_id])
    ban = project.bans.by_writers.find(params[:ban_id])
    ban.turn_down!
    redirect_to project_ban_path(project, ban), notice: "Turned down the appeal."
  end
end
