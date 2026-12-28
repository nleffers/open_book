# Support asking to see this user's account, or the flag that it can now. Only one is shown at a time.
class AccessRequests::BannerComponent < ApplicationComponent
  def initialize(user:)
    @user = user
  end

  private
    attr_reader :user

    def allowed
      @allowed ||= user.access_requests.active.last
    end

    def pending
      @pending ||= user.access_requests.pending.last
    end
end
