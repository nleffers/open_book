# Takes the place of the page someone is on when they lose access to its project, so it's announced.
class Readerships::RemovedComponent < ApplicationComponent
  def initialize(readership:)
    @readership = readership
  end

  private
    attr_reader :readership
end
