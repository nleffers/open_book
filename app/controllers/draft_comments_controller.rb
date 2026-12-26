# Every comment readers have made on a draft, newest first, for its writer. Seeing one here marks it read.
class DraftCommentsController < ApplicationController
  def index
    @project = Current.user.projects.find(params[:project_id])
    @draft = @project.drafts.find_by!(number: params[:draft_number])
    # Loaded before they're marked read, so the page can say which ones were unread.
    @comments = @draft.comments.from_readers.includes(chapter: :draft, readership: :user).order(created_at: :desc).page(params[:page]).load
    Current.user.read_comments(Comment.where(id: @comments.map(&:id)))
  end
end
