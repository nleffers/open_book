# A moderator closing a reported comment they're done with, and every report of it.
class Moderation::ClosuresController < Moderation::BaseController
  def create
    reported_comment = ReportedComment.find(params[:reported_comment_id])
    reported_comment.close!
    redirect_to moderation_reported_comment_path(reported_comment), notice: "Closed."
  end
end
