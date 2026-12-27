# Reporting a comment to the moderators (#84). Anyone who can see it can, except whoever made it.
class ReportsController < ApplicationController
  include CommentedChapter
  before_action :set_comment, :set_reported
  # By account.
  rate_limit to: 10, within: 3.minutes, only: :create, by: -> { Current.user.id }, with: :refuse_for_now

  def new
  end

  def create
    ReportedComment.for(@comment).add_report(by: Current.user, note:)
    # Once it's reported, the page says so.
    redirect_to helpers.report_path_for(@comment, @posting)
  end

  private
    # With what they typed still in the form.
    def refuse_for_now
      @note = note
      flash.now[:alert] = "Try again in a few minutes."
      render :new, status: :too_many_requests
    end

    def note
      params.expect(report: [ :note ])[:note]
    end

    def set_comment
      @comment = @chapter.comments.undeleted.find(params[:comment_id])
      raise ActiveRecord::RecordNotFound if @comment.commenter == Current.user
    end

    # Whether they've reported it already, which the page says in place of the form.
    def set_reported
      @reported = @comment.reported_comment&.reported_by?(Current.user)
    end
end
