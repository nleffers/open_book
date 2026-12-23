# The link sent to a new email address. Opening it changes nothing, since some email services open links to check them: the
# page has a button that confirms the address. It works without signing in.
class EmailConfirmationsController < ApplicationController
  allow_unauthenticated_access
  before_action :set_user_by_token

  def show
  end

  def update
    if @user.confirm_email_address
      redirect_to authenticated? ? profile_path : new_session_path, notice: "Confirmed #{@email_address}. Sign in with it from now on."
    else
      render :show, status: :unprocessable_content
    end
  end

  private
    # A link that's expired, been used or been tampered with all look the same.
    def set_user_by_token
      @user = User.find_by_token_for(:email_confirmation, params[:token])
      return render :invalid, status: :not_found unless @user

      @email_address = @user.unconfirmed_email_address
    end
end
