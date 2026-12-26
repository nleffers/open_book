# A moderator turning down an appeal. The ban stays.
class Moderation::RefusalsController < Moderation::BaseController
  def create
    ban = Ban.by_moderators.find(params[:ban_id])
    ban.turn_down!
    redirect_to moderation_ban_path(ban), notice: "Turned down the appeal."
  end
end
