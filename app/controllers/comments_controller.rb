class CommentsController < ApplicationController
  def create
    @project = Project.visible_to(Current.user).find(params[:project_id])
    @draft = @project.drafts.visible_to(Current.user).find_by!(number: params[:draft_number])
    @chapter = @draft.chapters.visible_to(Current.user).find_by!(position: params[:chapter_position])
    @readership = Current.user.current_readerships.find_by(project: @project)
    comment = @chapter.comments.build(comment_params.merge(readership: @readership))

    if comment.save
      render turbo_stream: turbo_stream.replace("comment_form", partial: "comments/form", locals: { comment: Comment.new(start_offset: comment.start_offset, end_offset: comment.end_offset) })
    else
      render turbo_stream: turbo_stream.replace("comment_form", partial: "comments/form", locals: { comment: comment }), status: :unprocessable_content
    end
  end

  private

  def comment_params
    params.expect(comment: [ :body, :start_offset, :end_offset ])
  end
end
