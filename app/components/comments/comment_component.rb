# A comment on a chapter, with the buttons for whoever is looking.
class Comments::CommentComponent < ApplicationComponent
  include ViewComponent::Serializable

  # The viewer is the reader who's looking. The writer has no readership, so it's nil for them. On Open Mic, the posting is passed,
  # for where the buttons go. A live update goes to everyone on the page, so it doesn't know who's looking.
  def initialize(comment:, for_writer:, viewer: nil, posting: nil, live: false)
    @comment = comment
    @for_writer = for_writer
    @viewer = viewer
    @posting = posting
    @live = live
  end

  private
    attr_reader :comment, :for_writer, :viewer, :posting, :live

    # People can only edit and delete their own comments, and only vote on or report other people's. A live update has both sets of
    # buttons, and the box takes the wrong ones off. See addToList in passage_controller.js.
    def own?
      !live && comment.readership_id == viewer&.id
    end

    def own_buttons?
      live || own?
    end

    # Its highlight is green, for the writer only. passage_controller.js takes this out once the highlight is opened.
    def unread?
      for_writer && comment.unread?
    end
end
