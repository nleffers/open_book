class RegistrationsController < ApplicationController
  include EmailLimit
  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_registration_path, alert: "Try again later." }
  limit_emails only: :create, with: -> { redirect_to new_registration_path, alert: "Try again tomorrow." }

  # Coming from an invite, the address it was sent to is filled in.
  def new
    @user = User.new(email_address: invited_address)
  end

  def create
    @user = User.new(registration_params)
    # The link in an invite's email already shows that the address is theirs.
    @user.email_address_confirmed_at = Time.current if @user.email_address == invited_address

    if !@user.save
      render :new, status: :unprocessable_content
    elsif @user.email_address_confirmed_at?
      start_new_session_for @user
      redirect_to after_authentication_url, notice: "Welcome to Open Book."
    else
      RegistrationsMailer.confirm(@user).deliver_later
      redirect_to new_session_path, notice: "We've sent a link to #{@user.email_address}. Open it to confirm your address and finish signing up."
    end
  end

  private
    def invited_address
      Invitation.find_by_token_for(:acceptance, params[:invitation])&.email_address
    end

    def registration_params
      params.expect(user: [ :name, :pen_name, :email_address, :password, :password_confirmation, :adult_confirmation ])
    end
end
