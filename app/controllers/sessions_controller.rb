class SessionsController < ApplicationController
  include EmailLimit
  allow_unauthenticated_access only: %i[ new create ]
  # Support accounts sign out here too.
  skip_before_action :keep_staff_in_their_pages, only: :destroy
  # The demo signs out here too.
  skip_before_action :keep_demo_accounts_read_only, only: :destroy
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_session_path, alert: "Try again later." }
  # Signing in only sends an email if the address hasn't been confirmed.
  limit_emails only: :create, if: :unconfirmed?, with: -> { redirect_to new_session_path, alert: "Try again tomorrow." }

  def new
    @demo = User.demo_writer.present?
  end

  def create
    if user = User.authenticate_by(email_address: params[:email_address].to_s, password: params[:password].to_s)
      sign_in user
    else
      redirect_to new_session_path, alert: "Try another email address or password."
    end
  end

  def destroy
    terminate_session
    redirect_to new_session_path, status: :see_other
  end

  private
    def unconfirmed?
      User.exists?(email_address: params[:email_address].to_s, email_address_confirmed_at: nil)
    end

    # Someone who's banned, or hasn't confirmed their address, is only told so once their password is right.
    def sign_in(user)
      if user.banned?
        redirect_to new_session_path, alert: "This account is banned. The email about it says why, and how to appeal."
      elsif !user.email_address_confirmed_at?
        RegistrationsMailer.confirm(user).deliver_later
        redirect_to new_session_path, alert: "Confirm your email address first. We've sent a new link to #{user.email_address}."
      else
        start_new_session_for user
        redirect_to after_authentication_url
      end
    end
end
