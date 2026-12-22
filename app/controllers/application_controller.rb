class ApplicationController < ActionController::Base
  include Authentication
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  before_action :keep_support_accounts_in_support
  before_action :keep_demo_accounts_read_only

  private
    # A support account is only for support (#29), so the rest of the app sends it to the support pages.
    def keep_support_accounts_in_support
      redirect_to support_root_path if Current.user&.support?
    end

    # The demo accounts (#31) can look at anything they could normally see, and change nothing.
    def keep_demo_accounts_read_only
      redirect_back_or_to root_path, alert: "The demo can't change anything." if Current.user&.demo? && !request.get? && !request.head?
    end
end
