# A moderator finding out who made a reported comment. It's logged before it's shown.
class Moderation::IdentityChecksController < Moderation::BaseController
  def create
    reported_comment = ReportedComment.find(params[:reported_comment_id])
    check = reported_comment.identity_checks.create!(moderator: Current.user)
    redirect_to moderation_reported_comment_path(reported_comment), flash: { identity_check_id: check.id }
  end
end
