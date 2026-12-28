# Edit and Delete, for whoever wrote the comment. While the form is open, it takes the place of the comment's text.
class Comments::OwnComponent < ApplicationComponent
  include CommentsHelper

  def initialize(comment:, posting: nil)
    @comment = comment
    @posting = posting
  end

  private
    attr_reader :comment, :posting

    def url
      comment_path_for(comment, posting)
    end
end
