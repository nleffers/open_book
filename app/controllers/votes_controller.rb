# A reader agreeing or disagreeing with a comment. The writer has no readership, so can't.
class VotesController < ApplicationController
  before_action :set_comment_and_readership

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
    def set_comment_and_readership
      @project = Project.visible_to(Current.user).find(params[:project_id])
      @draft = @project.drafts.visible_to(Current.user).find_by!(number: params[:draft_number])
      @chapter = @draft.chapters.visible_to(Current.user).find_by!(position: params[:chapter_position])
      @comment = @chapter.comments.find(params[:comment_id])
      @readership = Current.user.current_readerships.find_by!(project: @project)
    end

    # Only to the reader who pressed it. Every copy of the comment on their page has the class, so the open box updates too.
    def render_buttons(vote)
      render turbo_stream: turbo_stream.update_all(".#{helpers.dom_id(@comment, :vote)}", partial: "comments/vote", locals: { comment: @comment, vote: vote })
    end
end
