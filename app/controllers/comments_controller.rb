# Comments on a chapter: by its readers and the writer, or on Open Mic (posting_id) by anyone signed in. People can only
# edit and delete their own.
class CommentsController < ApplicationController
  include CommentedChapter
  # By account, on every chapter together.
  rate_limit to: 20, within: 3.minutes, only: :create, by: -> { Current.user.id }, with: :refuse_for_now
  before_action :set_readership
  before_action :set_own_comment, only: %i[ update destroy ]

  def create
    comment = @chapter.comments.build(comment_params.merge(readership: @readership))

    if comment.save
      render_form Comment.new(start_offset: comment.start_offset, end_offset: comment.end_offset)
    else
      render_form comment, status: :unprocessable_content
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
    render turbo_stream: turbo_stream.update_all(".#{helpers.dom_id(@comment, :content)}", partial: "comments/deleted", locals: { comment: @comment })
  end

  private
    # With what they typed still in the form.
    def refuse_for_now
      comment = Comment.new(comment_params)
      comment.errors.add(:base, "Try again in a few minutes.")
      render_form comment, status: :too_many_requests
    end

    def render_form(comment, status: :ok)
      render turbo_stream: turbo_stream.replace("comment_form", partial: "comments/form", locals: { comment:, url: form_url }), status:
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
