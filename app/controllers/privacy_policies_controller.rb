# What Open Book keeps, and who can see it (#136). Change the page whenever any of that changes.
class PrivacyPoliciesController < ApplicationController
  allow_unauthenticated_access
  skip_before_action :keep_staff_in_their_pages

  def show
  end
end
