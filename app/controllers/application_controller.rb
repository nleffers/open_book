class ApplicationController < ActionController::Base
  include Authentication
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  before_action :keep_staff_in_their_pages
  before_action :keep_demo_accounts_read_only

  private
    # A support account is only for support (#29), and a moderator account only for moderation (#73), so the rest of the app sends
    # them to their own pages.
    def keep_staff_in_their_pages
      if Current.user&.support?
        redirect_to support_root_path
      elsif Current.user&.moderator?
        redirect_to moderation_root_path
      end
    end

    # For the support and moderation pages. Until it's done, they send someone to it and it brings them back.
    def require_second_step
      return if Current.session.second_step_at?

      session[:return_to_after_authenticating] = request.url if request.get? || request.head?
      redirect_to Current.user.otp_secret? ? new_second_step_path : new_authenticator_path
    end

    # The demo accounts (#31) can look at anything they could normally see, and change nothing.
    def keep_demo_accounts_read_only
      redirect_back_or_to root_path, alert: "The demo can't change anything." if Current.user&.demo? && !request.get? && !request.head?
    end
end
