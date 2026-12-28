# Puts a reader off copying what's inside, which is passed as a block. It can't stop someone who's determined to.
class Chapters::ProtectedComponent < ApplicationComponent
  def initialize(unit:)
    @unit = unit
  end

  private
    attr_reader :unit
end
