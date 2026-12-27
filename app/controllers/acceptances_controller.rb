# Accepting an invite, from the page its link opens. It has to be with the account the invite was sent to.
class AcceptancesController < ApplicationController
  def create
    invitation = Invitation.not_hidden.find_by_token_for(:acceptance, params[:invitation_token])
    return render "invitation_links/expired", status: :not_found unless invitation
    return redirect_to invitation_path(params[:invitation_token]) unless invitation.acceptable_by?(Current.user)

    readership = invitation.accept(Current.user)
    redirect_to invitation.project, notice: "You're a reader of #{invitation.project.title}, as #{readership.pseudonym}."
  end
end
