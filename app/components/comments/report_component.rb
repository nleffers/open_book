# What can be done about someone else's comment. Everyone can report it, and the writer can ban the reader who made it.
class Comments::ReportComponent < ApplicationComponent
  include CommentsHelper

  def initialize(comment:, for_writer:, posting: nil)
    @comment = comment
    @for_writer = for_writer
    @posting = posting
  end

  private
    attr_reader :comment, :for_writer, :posting
end
