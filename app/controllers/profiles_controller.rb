# The signed-in user's own page, from the menu in the header. Nobody else can see it.
class ProfilesController < ApplicationController
  include EmailLimit
  before_action :set_user
  # Each try can guess at the current password, or send an email.
  rate_limit to: 10, within: 3.minutes, only: %i[ update destroy ], if: :gives_password?, with: -> { redirect_to profile_path, alert: "Try again later." }
  limit_emails only: :update, if: :gives_new_address?, with: -> { redirect_to profile_path, alert: "Try again tomorrow." }

  def show
    @sessions = @user.sessions.unexpired.order(created_at: :desc)
  end

  def edit
  end

  def update
    if @user.update(user_params)
      EmailAddressesMailer.confirm(@user).deliver_later if user_params[:unconfirmed_email_address].present?
      if @user.saved_change_to_password_digest?
        # Everywhere but here.
        @user.sessions.where.not(id: Current.session.id).destroy_all
        DisconnectJob.perform_later(@user)
      end
      respond_to do |format|
        format.html { redirect_to profile_path, notice: "Saved your profile." }
        # The header's light and dark toggle and text sizes, which stay on the page they're on.
        format.json { head :no_content }
      end
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    if @user.authenticate(params.expect(user: [ :password_challenge ])[:password_challenge])
      DeleteAccountJob.perform_later(@user)
      @user.sessions.destroy_all
      terminate_session
      redirect_to new_session_path, notice: "Your account is being deleted.", status: :see_other
    else
      @user.errors.add(:password_challenge, :invalid)
      render :edit, status: :unprocessable_content
    end
  end

  private
    # Nothing that needs the current password is saved without it, and no email is sent.
    def gives_password?
      params[:user].try(:key?, :password_challenge)
    end

    def gives_new_address?
      params[:user].try(:key?, :unconfirmed_email_address) && params[:user][:unconfirmed_email_address].present?
    end

    # Not Current.user itself, because the header shows its name, even one that's just been refused.
    def set_user
      @user = User.find(Current.user.id)
    end

    def user_params
      attributes = params.expect(user: [ :name, :pen_name, :email_notifications, :in_app_notifications, :color_scheme, :text_size,
        :unconfirmed_email_address, :password, :password_confirmation, :password_challenge ])
      # Changing how you sign in needs the current password. Without this, leaving the field out would skip the check.
      attributes[:password_challenge] ||= "" if attributes.key?(:unconfirmed_email_address) || attributes.key?(:password)
      attributes
    end
end
