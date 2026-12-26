# A moderator deleting a comment that was reported.
class Moderation::CommentsController < Moderation::BaseController
  def destroy
    reported_comment = ReportedComment.find(params[:reported_comment_id])
    reported_comment.comment.remove!(by_moderator: true) if reported_comment.comment_up?
    redirect_to moderation_reported_comment_path(reported_comment), notice: "Deleted the comment.", status: :see_other
  end
end
