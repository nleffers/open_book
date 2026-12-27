# What both pages of the second step of signing in share: typing a code, and setting up the app that makes them (decision record 0026).
# Support and moderator accounts get here once their password is right (ApplicationController#require_second_step).
module SecondStep
  extend ActiveSupport::Concern

  TRIES_PER_DAY = 20

  included do
    skip_before_action :keep_staff_in_their_pages
    before_action :require_staff
    # One count for both, so nobody can keep guessing.
    rate_limit to: TRIES_PER_DAY, within: 1.day, scope: "second_step", by: -> { Current.user.id }, only: :create,
      with: -> { redirect_to url_for(action: :new), alert: "Try again tomorrow." }
  end

  private
    # Anyone else gets Not found, as if it weren't there.
    def require_staff
      raise ActiveRecord::RecordNotFound unless Current.user.staff?

      redirect_to root_path if Current.session.second_step_at?
    end

    def finish_signing_in
      Current.session.touch(:second_step_at)
      redirect_to after_authentication_url
    end

    def refuse_code
      flash.now[:alert] = "That code isn't right. Try the one your app shows now."
      render :new, status: :unprocessable_content
    end
end
