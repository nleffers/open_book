# A reader turning notification emails for a project on or off, from the project's page.
class ReaderEmailsController < ApplicationController
  def update
    readership = Current.user.current_readerships.find_by!(project_id: params[:project_id])
    readership.update!(params.expect(readership: [ :emails ]))
    redirect_to project_path(readership.project), notice: readership.emails? ? "You'll get emails about new chapters." : "You won't get emails about new chapters."
  end
end
