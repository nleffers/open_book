# Signing out another device, from the profile page. Signing out of this one is SessionsController#destroy.
class OtherSessionsController < ApplicationController
  def destroy
    Current.user.sessions.where.not(id: Current.session.id).destroy_by(id: params[:id])
    # Pages still open there would go on getting live updates.
    DisconnectJob.perform_later(Current.user)
    redirect_to profile_path, notice: "Signed out that device.", status: :see_other
  end
end
