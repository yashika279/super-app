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

  # The browser is shared between tests; start each one at desktop size
  # (tests that need a small screen resize it themselves).
  setup { page.driver.browser.manage.window.resize_to(1400, 1400) }

  # Signs in through the real pages: password, then the authenticator code.
  def sign_in_as(user, password: SessionTestHelper::PASSWORD)
    visit new_session_path
    fill_in "Email address", with: user.email_address
    fill_in "Password", with: password
    click_on "Continue"
    fill_in "Code", with: ROTP::TOTP.new(user.reload.otp_secret).now
    click_on "Sign in"
    assert_selector ".app-topbar", text: user.name
  end
end
