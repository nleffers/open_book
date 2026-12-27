# The comments people have reported.
class Moderation::ReportedCommentsController < Moderation::BaseController
  def index
    @reported_comments = ReportedComment.in_order.includes(:comment, :reports).page(params[:page])
  end

  # Who the commenter is only shows once, right after the moderator asks (IdentityChecksController). Asking again is logged again.
  def show
    @reported_comment = ReportedComment.find(params[:id])
    @identity_check = @reported_comment.identity_checks.find_by(id: flash[:identity_check_id], moderator: Current.user)
    @identity_checks = @reported_comment.identity_checks.includes(:moderator)
    @readership = @reported_comment.readership
    @project_ban = @readership.bans.current.by_moderators.first if @readership
    @app_ban = @reported_comment.commenter&.bans&.current&.first
  end
end
