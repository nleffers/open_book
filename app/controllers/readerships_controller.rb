# A project's readers. They're added by accepting an invite. The writer removes them, and a reader turns their own emails
# about the project on or off.
class ReadershipsController < ApplicationController
  def update
    readership = Current.user.invited_readerships.find_by!(project_id: params[:project_id], id: params[:id])
    readership.update!(params.expect(readership: [ :emails ]))
    redirect_to readership.project, notice: readership.emails? ? "You'll get emails about new chapters." : "You won't get emails about new chapters."
  end

  def destroy
    project = Current.user.projects.find(params[:project_id])
    readership = project.readerships.invited.find(params[:id])
    readership.remove!
    redirect_to project, notice: "Removed #{readership.user.email_address}.", status: :see_other
  end
end
