# The link sent to someone who's just signed up. It shows that they can read the address's email, and the password shows that they're
# who signed up. Without the password, someone could sign up with another person's address, and get in once that person confirmed it.
class RegistrationConfirmationsController < ApplicationController
  allow_unauthenticated_access
  # Each try can guess at the password.
  rate_limit to: 10, within: 3.minutes, only: :update, with: -> { redirect_to registration_confirmation_path(params[:token]), alert: "Try again later." }
  before_action :set_user_by_token

  def show
  end

  def update
    if @user.authenticate(params.expect(user: [ :password ])[:password])
      @user.touch(:email_address_confirmed_at)
      start_new_session_for @user
      redirect_to after_authentication_url, notice: "Welcome to Open Book."
    else
      @user.errors.add(:password, :invalid)
      render :show, status: :unprocessable_content
    end
  end

  private
    # A link that's expired, been used or been tampered with all look the same.
    def set_user_by_token
      @user = User.find_by_token_for(:registration_confirmation, params[:token])
      render :invalid, status: :not_found unless @user
    end
end
