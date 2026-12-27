# The link in the email about a ban: why they were banned, and a form to appeal it. It works without signing in. The page also says
# how the appeal went.
class AppealsController < ApplicationController
  allow_unauthenticated_access
  before_action :set_ban_by_token

  def show
  end

  def update
    if !@ban.can_be_appealed? || @ban.send_appeal(params.expect(ban: [ :appeal ])[:appeal])
      redirect_to appeal_path(params[:token])
    else
      # As it was, so the page still has the form.
      @ban.restore_attributes([ :appealed_at ])
      render :show, status: :unprocessable_content
    end
  end

  private
    # A link that's been tampered with looks the same as one whose project is gone.
    def set_ban_by_token
      @ban = Ban.find_by_token_for(:appeal, params[:token])
      return render :invalid, status: :not_found unless @ban

      @hides_projects = @ban.hidden_projects.exists?
    end
end
