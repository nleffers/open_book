# A user's notifications, from the bell in the header: invites to read a project, appeals against their bans, unread comments on
# their own drafts, and news from the projects they still read.
class NotificationsController < ApplicationController
  def index
    @invitations = Current.user.invitations.includes(project: :writer).order(updated_at: :desc)
    @appeals = Current.user.appeals_waiting.includes(readership: :project).order(:appealed_at)
    @commented_drafts = Current.user.drafts_with_unread_comments.includes(:project).order(:project_id, :number)
    @notifications = Current.user.notifications.includes(draft: :project).order(created_at: :desc)
  end

  # Opening one marks it read and goes to its draft.
  def show
    notification = Current.user.notifications.find(params[:id])
    notification.read!
    redirect_to project_draft_path(notification.draft.project, notification.draft.number)
  end
end
