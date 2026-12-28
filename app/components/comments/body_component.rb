# What a comment says.
class Comments::BodyComponent < ApplicationComponent
  include ViewComponent::Serializable

  def initialize(comment:)
    @comment = comment
  end

  private
    attr_reader :comment
end
