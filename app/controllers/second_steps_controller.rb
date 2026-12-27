# The second step of signing in, for support and moderator accounts: a code from their authenticator app.
class SecondStepsController < ApplicationController
  include SecondStep
  before_action -> { redirect_to new_authenticator_path }, unless: -> { Current.user.otp_secret? }

  def new
  end

  def create
    Current.user.use_otp(params[:otp]) ? finish_signing_in : refuse_code
  end
end
