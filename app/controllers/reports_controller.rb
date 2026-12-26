# Reporting a comment to the moderators (#84). Anyone who can see it can, except whoever made it.
class ReportsController < ApplicationController
  include CommentedChapter
  before_action :set_comment

  def new
  end

  def create
    ReportedComment.for(@comment).add_report(by: Current.user, note: params.expect(report: [ :note ])[:note])
    redirect_to new_report_path
  end

  private
    def set_comment
      @comment = @chapter.comments.undeleted.find(params[:comment_id])
      raise ActiveRecord::RecordNotFound if @comment.commenter == Current.user
    end

    # Once it's reported, the page says so.
    def new_report_path
      @posting ? new_posting_comment_report_path(@posting, @comment) : new_project_draft_chapter_comment_report_path(@project, @draft.number, @chapter.position, @comment)
    end
end
