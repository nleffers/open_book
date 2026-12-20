# The writer sends and cancels invites on their project's page. The person invited opens the link in the email,
# and accepts it signed in with the address it was sent to.
class InvitationsController < ApplicationController
  allow_unauthenticated_access only: :show
  before_action :set_own_project, only: %i[ create destroy ]
  before_action :set_invitation_by_token, only: %i[ show accept ]
  # Each invite sends an email, so the writer can't send a flood of them.
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to project_path(params[:project_id]), alert: "Try again later." }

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
    invitation = @project.invitations.find(params[:id])
    invitation.destroy!
    redirect_to @project, notice: "Cancelled the invite to #{invitation.email_address}.", status: :see_other
  end

  # Opening the link accepts nothing, because some email services open links to check them.
  def show
    return if authenticated?

    session[:return_to_after_authenticating] = request.url
    @has_account = User.exists?(email_address: @invitation.email_address)
  end

  def accept
    return redirect_to invitation_path(params[:token]) unless @invitation.for?(Current.user)

    readership = @invitation.accept(Current.user)
    redirect_to @invitation.project, notice: "You're a reader of #{@invitation.project.title}, as #{readership.pseudonym}."
  end

  private
    def set_own_project
      @project = Current.user.projects.find(params[:project_id])
    end

    # A link that's expired, been tampered with, or belongs to an invite that's gone, all look the same.
    def set_invitation_by_token
      @invitation = Invitation.find_by_token_for(:acceptance, params[:token])
      render :expired, status: :not_found unless @invitation
    end
end
