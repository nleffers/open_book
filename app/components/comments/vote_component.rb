# A reader's Agree and Disagree buttons. The one they chose is pressed, and pressing it again takes it back.
class Comments::VoteComponent < ApplicationComponent
  include CommentsHelper

  def initialize(comment:, vote:, posting: nil)
    @comment = comment
    @vote = vote
    @posting = posting
  end

  private
    attr_reader :comment, :vote, :posting

    def chosen?(agree)
      vote&.agree == agree
    end
end
