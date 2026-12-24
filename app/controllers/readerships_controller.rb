# A project's readers. They're added by accepting an invite. The writer can remove any of them. A reader can leave, and turn
# their own emails about the project on or off.
class ReadershipsController < ApplicationController
  def update
    readership = Current.user.invited_readerships.find_by!(project_id: params[:project_id], id: params[:id])
    readership.update!(params.expect(readership: [ :emails ]))
    redirect_to readership.project, notice: readership.emails? ? "You'll get emails about new chapters." : "You won't get emails about new chapters."
  end

  def destroy
    project = Project.visible_to(Current.user).find(params[:project_id])
    writer = project.writer == Current.user
    readerships = writer ? project.readerships : project.readerships.where(user: Current.user)
    readership = readerships.invited.find(params[:id])
    readership.remove!

    if writer
      readership.broadcast_removal
      redirect_to project, notice: "Removed #{readership.user.email_address}.", status: :see_other
    else
      redirect_to root_path, notice: "You've left #{project.title}.", status: :see_other
    end
  end
end
