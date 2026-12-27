# Setting up an authenticator app, the first time a support or moderator account signs in. It's only saved once it's made a right code.
class AuthenticatorsController < ApplicationController
  include SecondStep
  # Or someone with only the password could set up their own.
  before_action -> { redirect_to new_second_step_path }, if: -> { Current.user.otp_secret? }
  before_action :set_secret

  def new
  end

  def create
    if Current.user.use_otp(params[:otp], secret: @secret)
      session.delete(:otp_secret)
      finish_signing_in
    else
      refuse_code
    end
  end

  private
    # Kept in the cookie, which is encrypted, so that reloading the page doesn't change the QR code.
    def set_secret
      @secret = session[:otp_secret] ||= ROTP::Base32.random
    end
end
