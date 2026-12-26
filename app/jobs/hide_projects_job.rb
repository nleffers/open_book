# Takes readers off a banned writer's pages they have open. It's a job because Open Mic can have a lot of readers. Everything else
# about hiding the projects happens by itself, because of the ban (Project.not_hidden).
class HideProjectsJob < ApplicationJob
  def perform(writer)
    Readership.current.where(project: writer.projects).find_each(&:broadcast_ban) if writer.banned?
  end
end
