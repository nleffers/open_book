# A reader agreeing or disagreeing with a comment, in a private chapter or on Open Mic (posting_id). The writer has no
# readership, so can't.
class VotesController < ApplicationController
  include CommentedChapter
  before_action :set_readership, :set_comment

  def update
    vote = @comment.votes.find_or_initialize_by(readership: @readership)

    if vote.update(params.expect(vote: [ :agree ]))
      render_buttons vote
    else
      head :unprocessable_content
    end
  end

  def destroy
    @comment.votes.find_by(readership: @readership)&.destroy
    render_buttons nil
  end

  private
    def set_comment
      raise ActiveRecord::RecordNotFound unless @readership

      @comment = @chapter.comments.undeleted.find(params[:comment_id])
    end

    # Only to the reader who pressed it. Every copy of the comment on their page has the class, so the open box updates too.
    def render_buttons(vote)
      render turbo_stream: turbo_stream.update_all(".#{helpers.dom_id(@comment, :vote)}", partial: "comments/vote", locals: { comment: @comment, vote: vote, posting: @posting })
    end
end
