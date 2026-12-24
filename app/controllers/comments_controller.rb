# Comments on a chapter: by its readers and the writer, or on Open Mic (posting_id) by anyone signed in. People can only
# edit and delete their own.
class CommentsController < ApplicationController
  before_action :set_chapter_and_readership
  before_action :set_own_comment, only: %i[ update destroy ]

  def create
    comment = @chapter.comments.build(comment_params.merge(readership: @readership))

    if comment.save
      render turbo_stream: turbo_stream.replace("comment_form", partial: "comments/form", locals: { comment: Comment.new(start_offset: comment.start_offset, end_offset: comment.end_offset), url: form_url })
    else
      render turbo_stream: turbo_stream.replace("comment_form", partial: "comments/form", locals: { comment: comment, url: form_url }), status: :unprocessable_content
    end
  end

  # The new text goes to everyone in a broadcast. It's in the response too, along with the form, closed again.
  def update
    if @comment.update(params.expect(comment: [ :body ]))
      render turbo_stream: [
        turbo_stream.update_all(".#{helpers.dom_id(@comment, :body)}", partial: "comments/body", locals: { comment: @comment }),
        own_buttons
      ]
    else
      render turbo_stream: own_buttons, status: :unprocessable_content
    end
  end

  def destroy
    @comment.remove!
    render turbo_stream: turbo_stream.update_all(".#{helpers.dom_id(@comment, :content)}", partial: "comments/deleted")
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

    # The writer's comments have no readership.
    def set_own_comment
      @comment = @chapter.comments.undeleted.where(readership: @readership).find(params[:id])
    end

    def own_buttons
      turbo_stream.update_all(".#{helpers.dom_id(@comment, :own)}", partial: "comments/own", locals: { comment: @comment, posting: @posting })
    end

    def form_url
      @posting ? posting_comments_path(@posting) : project_draft_chapter_comments_path(@project, @draft.number, @chapter.position)
    end

    def comment_params
      params.expect(comment: [ :body, :start_offset, :end_offset ])
    end
end
