class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[ new create ]
  # Support accounts sign out here too.
  skip_before_action :keep_support_accounts_in_support, only: :destroy
  # The demo signs out here too.
  skip_before_action :keep_demo_accounts_read_only, only: :destroy
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_session_path, alert: "Try again later." }

  def new
  end

  def create
    if user = User.authenticate_by(params.permit(:email_address, :password))
      start_new_session_for user
      redirect_to after_authentication_url
    else
      redirect_to new_session_path, alert: "Try another email address or password."
    end
  end

  def destroy
    terminate_session
    redirect_to new_session_path, status: :see_other
  end
end
