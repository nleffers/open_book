# Deletes a project and everything in it (#79). It's a job for the same reason as DeleteAccountJob: a long one could take
# longer than a request is allowed.
class DeleteProjectJob < ApplicationJob
  def perform(project)
    project.destroy!
  end
end
