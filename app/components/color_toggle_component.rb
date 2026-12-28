# "Dark mode" while the page is light, and "Light mode" while it's dark. When it's up to the device, only the browser knows which that
# is, so both are here and .color-toggle in application.css shows one.
class ColorToggleComponent < ApplicationComponent
  def initialize(user:)
    @user = user
  end

  private
    attr_reader :user
end
