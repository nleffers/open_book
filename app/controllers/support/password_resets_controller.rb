# Sends the user the same email as "Forgot password", to their own address. Support can't set a password itself.
class Support::PasswordResetsController < Support::BaseController
  def create
    user = User.find(params[:user_id])
    PasswordsMailer.reset(user).deliver_later
    redirect_to support_user_path(user), notice: "Sent a password reset email to #{user.email_address}."
  end
end
