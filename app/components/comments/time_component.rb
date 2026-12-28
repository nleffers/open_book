# How long ago a comment was made, and exactly when in a tooltip. Everyone gets the same live updates, so it's sent in UTC, and
# time_ago_controller.js changes it. It's a button so that a tap or the Tab key can open the tooltip too.
class Comments::TimeComponent < ApplicationComponent
  def initialize(comment:)
    @comment = comment
  end

  private
    attr_reader :comment
end
