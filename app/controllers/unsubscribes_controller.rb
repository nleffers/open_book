# The link at the bottom of a notification email. Opening it changes nothing, since some email services open links to
# check them: the page has a button that turns the emails off. It works without signing in.
class UnsubscribesController < ApplicationController
  allow_unauthenticated_access
  before_action :set_readership_by_token

  def show
  end

  def update
    @readership.update!(emails: false)
    redirect_to unsubscribe_path(params[:token])
  end

  private
    # A link that's been tampered with looks the same as one whose reader record is gone.
    def set_readership_by_token
      @readership = Readership.find_by_token_for(:unsubscribe, params[:token])
      render :invalid, status: :not_found unless @readership
    end
end
