require "view_component/test_helpers"

# render_inline renders a component on its own, without a page or a request to one. Capybara's matchers then check the result.
RSpec.configure do |config|
  config.include ViewComponent::TestHelpers, type: :component
  config.include Capybara::RSpecMatchers, type: :component
end
