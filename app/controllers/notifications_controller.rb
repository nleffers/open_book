# A user's notifications, from the bell in the header: invites to read a project, and news from the ones they still read.
class NotificationsController < ApplicationController
  def index
    @invitations = Current.user.invitations.includes(project: :writer).order(updated_at: :desc)
    @notifications = Current.user.notifications.includes(draft: :project).order(created_at: :desc)
  end

  # Opening one marks it read and goes to its draft.
  def show
    notification = Current.user.notifications.find(params[:id])
    notification.read!
    redirect_to project_draft_path(notification.draft.project, notification.draft.number)
  end
end
