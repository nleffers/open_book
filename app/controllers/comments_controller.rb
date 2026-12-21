# Comments on a chapter: by its readers and the writer, or on Open Mic (posting_id) by anyone signed in.
class CommentsController < ApplicationController
  before_action :set_chapter_and_readership

  def create
    comment = @chapter.comments.build(comment_params.merge(readership: @readership))

    if comment.save
      render turbo_stream: turbo_stream.replace("comment_form", partial: "comments/form", locals: { comment: Comment.new(start_offset: comment.start_offset, end_offset: comment.end_offset), url: form_url })
    else
      render turbo_stream: turbo_stream.replace("comment_form", partial: "comments/form", locals: { comment: comment, url: form_url }), status: :unprocessable_content
    end
  end

  private

  def set_chapter_and_readership
    if params[:posting_id]
      @posting = Posting.find(params[:posting_id])
      @chapter = @posting.chapter
      @readership = @posting.readership_for(Current.user)
    else
      @project = Project.visible_to(Current.user).find(params[:project_id])
      @draft = @project.drafts.visible_to(Current.user).find_by!(number: params[:draft_number])
      @chapter = @draft.chapters.visible_to(Current.user).find_by!(position: params[:chapter_position])
      @readership = Current.user.invited_readerships.find_by(project: @project)
    end
  end

  def form_url
    @posting ? posting_comments_path(@posting) : project_draft_chapter_comments_path(@project, @draft.number, @chapter.position)
  end

  def comment_params
    params.expect(comment: [ :body, :start_offset, :end_offset ])
  end
end
