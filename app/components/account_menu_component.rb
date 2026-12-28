# The signed-in user's menu, in the header. It opens to the left, so ml-auto keeps it on the right when the header wraps. Closed before
# Turbo keeps a copy of the page, so going back doesn't show it open.
class AccountMenuComponent < ApplicationComponent
  def initialize(user:)
    @user = user
  end

  private
    attr_reader :user
end
