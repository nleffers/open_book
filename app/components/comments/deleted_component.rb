# The note that takes a deleted comment's place.
class Comments::DeletedComponent < ApplicationComponent
  include ViewComponent::Serializable

  def initialize(comment:)
    @comment = comment
  end

  private
    attr_reader :comment

    def deleted_by
      comment.deleted_by_moderator? ? "a moderator" : "the commenter"
    end
end
