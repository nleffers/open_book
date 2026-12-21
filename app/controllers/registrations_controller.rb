class RegistrationsController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_registration_path, alert: "Try again later." }

  # Coming from an invite, the address it was sent to is filled in.
  def new
    @user = User.new(email_address: Invitation.find_by_token_for(:acceptance, params[:invitation])&.email_address)
  end

  def create
    @user = User.new(registration_params)

    if @user.save
      start_new_session_for @user
      redirect_to after_authentication_url, notice: "Welcome to Open Book."
    else
      render :new, status: :unprocessable_content
    end
  end

  private
    def registration_params
      params.expect(user: [ :name, :pen_name, :email_address, :password, :password_confirmation, :adult_confirmation ])
    end
end
