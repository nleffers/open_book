# The support pages (#29). Only support accounts get in. Anyone else gets Not found, as if they weren't there.
class Support::BaseController < ApplicationController
  skip_before_action :keep_staff_in_their_pages
  before_action :require_support, :require_second_step

  private
    def require_support
      raise ActiveRecord::RecordNotFound unless Current.user.support?
    end
end
