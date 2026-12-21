# The writer telling readers about chapters they can now see, in the app and by email.
class DraftNotificationsController < ApplicationController
  def create
    project = Current.user.projects.find(params[:project_id])
    draft = project.drafts.find_by!(number: params[:draft_number])
    count = draft.notify_readers(new_draft: params[:new_draft] == "true")
    redirect_to project_draft_path(project, draft.number), notice: "Notified #{helpers.pluralize(count, "reader")}."
  end
end
