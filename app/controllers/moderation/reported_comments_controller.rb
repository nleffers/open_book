# The comments people have reported.
class Moderation::ReportedCommentsController < Moderation::BaseController
  def index
    @reported_comments = ReportedComment.in_order.includes(:comment, :reports).page(params[:page])
  end

  # Who the commenter is only shows once, right after the moderator asks (IdentityChecksController). Asking again is logged again.
  def show
    @reported_comment = ReportedComment.find(params[:id])
    @identity_check = @reported_comment.identity_checks.find_by(id: flash[:identity_check_id], moderator: Current.user)
  end
end
