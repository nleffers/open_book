# A moderator lifting a ban that a moderator made. The record stays.
class Moderation::LiftsController < Moderation::BaseController
  def create
    ban = Ban.by_moderators.find(params[:ban_id])
    ban.lift!
    redirect_to moderation_ban_path(ban), notice: "Lifted the ban on #{ban.pseudonym}."
  end
end
