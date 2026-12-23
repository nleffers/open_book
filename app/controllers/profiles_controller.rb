# The signed-in user's own page, from the menu in the header. Nobody else can see it.
class ProfilesController < ApplicationController
  def show
  end

  def update
    Current.user.update!(params.expect(user: [ :email_notifications, :in_app_notifications ]))
    redirect_to profile_path, notice: "Saved your notification settings."
  end
end
