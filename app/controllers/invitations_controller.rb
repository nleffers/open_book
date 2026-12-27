# The writer sends and cancels invites on their project's page. The person invited opens the link in the email, or finds the
# invite with their notifications, and accepts it there (AcceptancesController) or declines it.
class InvitationsController < ApplicationController
  include EmailLimit
  allow_unauthenticated_access only: :show
  before_action :set_own_project, only: :create
  # Each invite sends an email, so the writer can't send a flood of them.
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to project_path(params[:project_id]), alert: "Try again later." }
  limit_emails only: :create, with: -> { redirect_to project_path(params[:project_id]), alert: "Try again tomorrow." }

  # Inviting someone again sends them a new link.
  def create
    invitation = @project.invitations.find_or_initialize_by(email_address: params.expect(invitation: [ :email_address ])[:email_address])

    # touch records when it was sent again, because saving an invite that hasn't changed doesn't.
    if invitation.save && invitation.touch
      InvitationsMailer.invite(invitation).deliver_later
      redirect_to @project, notice: "Invite sent to #{invitation.email_address}."
    else
      redirect_to @project, alert: "#{invitation.errors.full_messages.to_sentence}."
    end
  end

  def destroy
    project = Project.find(params[:project_id])
    writer = project.writer == Current.user
    invitations = writer ? project.invitations : Current.user.invitations.where(project:)
    invitation = invitations.find(params[:id])
    invitation.destroy!

    if writer
      redirect_to project, notice: "Cancelled the invite to #{invitation.email_address}.", status: :see_other
    else
      redirect_to notifications_path, notice: "Declined the invite to read #{project.title}.", status: :see_other
    end
  end

  # Opening the link accepts nothing, because some email services open links to check them.
  def show
    # A link that's expired, been tampered with, or belongs to an invite that's gone or a
    # project that's hidden, all look the same.
    @invitation = Invitation.not_hidden.find_by_token_for(:acceptance, params[:token])
    return render :expired, status: :not_found unless @invitation
    return if authenticated?

    session[:return_to_after_authenticating] = request.url
    @has_account = User.exists?(email_address: @invitation.email_address)
  end

  private
    def set_own_project
      @project = Current.user.projects.find(params[:project_id])
    end
end
