# Projects as books on a shelf, spines out. A book's color comes from its id, so it keeps it when others come and go. With no projects,
# it says what's passed as none.
class Projects::BookshelfComponent < ApplicationComponent
  def initialize(projects:, none:)
    @projects = projects
    @none = none
  end

  private
    attr_reader :projects, :none
end
