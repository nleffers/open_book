# Who made a comment.
class Comments::CommenterComponent < ApplicationComponent
  def initialize(comment:, for_writer:)
    @comment = comment
    @for_writer = for_writer
  end

  private
    attr_reader :comment, :for_writer

    # Only the writer sees it. A reader from Open Mic is only their pseudonym, even to the writer.
    def email_address
      comment.readership.user&.email_address if for_writer && comment.readership && !comment.readership.open_mic
    end
end
