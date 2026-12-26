# Deletes the projects of a writer whose ban from the app is over. It checks again, and holds on to the ban until it's done, because
# the ban may have been lifted since the job was queued.
class DeleteBannedProjectsJob < ApplicationJob
  def perform(ban)
    Ban.transaction do
      Ban.over.lock.find_by(id: ban.id)&.user&.projects&.each(&:destroy!)
    end
  end
end
