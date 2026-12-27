# Reporting a comment to the moderators (#84). Anyone who can see it can, except whoever made it.
class ReportsController < ApplicationController
  include CommentedChapter
  before_action :set_comment
  # By account.
  rate_limit to: 10, within: 3.minutes, only: :create, by: -> { Current.user.id }, with: :refuse_for_now

  def new
  end

  def create
    ReportedComment.for(@comment).add_report(by: Current.user, note:)
    redirect_to new_report_path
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

    # Once it's reported, the page says so.
    def new_report_path
      @posting ? new_posting_comment_report_path(@posting, @comment) : new_project_draft_chapter_comment_report_path(@project, @draft.number, @chapter.position, @comment)
    end
end
