class ApplicationController < ActionController::Base
  include Authentication
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  before_action :keep_support_accounts_in_support

  private
    # A support account is only for support (#29), so the rest of the app sends it to the support pages.
    def keep_support_accounts_in_support
      redirect_to support_root_path if Current.user&.support?
    end
end
