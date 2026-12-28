# Who can read a project, who's been invited, and who's banned. Only for the writer: it shows who is behind each pseudonym.
class Projects::ReadersComponent < ApplicationComponent
  def initialize(project:, readerships:, invitations:, bans:)
    @project = project
    @readerships = readerships
    @invitations = invitations
    @bans = bans
  end

  private
    attr_reader :project, :readerships, :invitations, :bans
end
