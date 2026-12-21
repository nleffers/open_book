# A reader's notifications, from the bell in the header. Only from projects they still read.
class NotificationsController < ApplicationController
  def index
    @notifications = Current.user.notifications.includes(draft: :project).order(created_at: :desc)
  end

  # Opening one marks it read and goes to its draft.
  def show
    notification = Current.user.notifications.find(params[:id])
    notification.read!
    redirect_to project_draft_path(notification.draft.project, notification.draft.number)
  end
end
