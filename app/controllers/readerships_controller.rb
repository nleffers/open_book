# The writer removes readers here. Nobody else can reach it. Readers are added by accepting an invite.
class ReadershipsController < ApplicationController
  before_action :set_project

  def destroy
    readership = @project.readerships.current.find(params[:id])
    readership.remove!
    redirect_to @project, notice: "Removed #{readership.user.email_address}.", status: :see_other
  end

  private
    def set_project
      @project = Current.user.projects.find(params[:project_id])
    end
end
