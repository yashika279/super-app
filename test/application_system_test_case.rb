require "test_helper"

# Capybara 3.40 resets Chrome between tests with
# Storage.clearDataForOrigin(origin: "*"), which Chrome 158+ rejects
# ("* is not a valid URL"). Clear the test server's own origin instead -
# it is the only site system tests visit. Remove once Capybara ships a fix.
module ClearTestServerOriginOnReset
  def execute_cdp(cmd, params = {})
    if cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"
      server = Capybara.current_session.server
      return unless server

      params = params.merge(origin: server.base_url)
    end

    super
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ClearTestServerOriginOnReset)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]
end
