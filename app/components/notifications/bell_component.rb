# In the header. Replaced live when a notification, an invite, an appeal or a comment arrives, so it's given the user instead of looking
# at Current.user. Turbo would load its page as soon as the pointer is over it, and then show that copy even if something new came in,
# so that's turned off.
class Notifications::BellComponent < ApplicationComponent
  include ViewComponent::Serializable

  def initialize(user:)
    @user = user
  end

  private
    attr_reader :user

    def count
      @count ||= user.notifications.unread.count + user.invitations.count + user.appeals_waiting.count + user.drafts_with_unread_comments.count
    end

    def label
      count.zero? ? "Notifications" : "Notifications, #{count} unread"
    end
end
