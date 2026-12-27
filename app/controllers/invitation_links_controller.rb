# The link in an invite's email, which works without signing in. Opening it accepts nothing, because some email services open links
# to check them. The page has a button for that (AcceptancesController).
class InvitationLinksController < ApplicationController
  allow_unauthenticated_access

  def show
    # A link that's expired, been tampered with, or belongs to an invite that's gone or a
    # project that's hidden, all look the same.
    @invitation = Invitation.not_hidden.find_by_token_for(:acceptance, params[:token])
    return render :expired, status: :not_found unless @invitation
    return @acceptable = @invitation.acceptable_by?(Current.user) if authenticated?

    return_here_after_authenticating
    @has_account = User.exists?(email_address: @invitation.email_address)
  end
end
