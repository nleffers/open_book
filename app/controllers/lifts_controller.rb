# The writer lifting a ban they made. The record stays.
class LiftsController < ApplicationController
  def create
    project = Current.user.projects.find(params[:project_id])
    ban = project.bans.by_writers.find(params[:ban_id])
    ban.lift!
    redirect_to project_ban_path(project, ban), notice: "Lifted the ban on #{ban.readership.pseudonym}."
  end
end
