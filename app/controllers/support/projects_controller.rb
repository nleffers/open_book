class Support::ProjectsController < Support::AllowedAccountController
  def show
    @project = @user.projects.find(params[:id])
    @drafts = @project.drafts
    @readerships = @project.readerships.includes(:user).order(:created_at)
    @invitations = @project.invitations.order(:created_at)
    @uploads = @project.uploads.order(created_at: :desc)
  end
end
