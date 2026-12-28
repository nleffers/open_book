# Three A's, from small to large, with the current size marked.
class TextSizeComponent < ApplicationComponent
  def initialize(user:)
    @user = user
  end

  private
    attr_reader :user
end
