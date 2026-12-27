# The moderation pages (#73). Only moderator accounts get in. Anyone else gets Not found, as if they weren't there.
class Moderation::BaseController < ApplicationController
  skip_before_action :keep_staff_in_their_pages
  before_action :require_moderator, :require_second_step

  private
    def require_moderator
      raise ActiveRecord::RecordNotFound unless Current.user.moderator?
    end
end
