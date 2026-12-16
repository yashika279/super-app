require "application_system_test_case"

class SignInTest < ApplicationSystemTestCase
  test "staff sign in with password and authenticator code, then sign out" do
    sign_in_as users(:one)
    assert_selector "h1", text: "Dashboard"

    find(".app-topbar .dropdown-toggle").click
    click_on "Sign out"

    assert_text "You have been signed out."
    visit root_path
    assert_selector "h1", text: "Sign in"
  end

  test "first sign-in sets up two-factor before anything else" do
    user = users(:two)

    visit new_session_path
    fill_in "Email address", with: user.email_address
    fill_in "Password", with: SessionTestHelper::PASSWORD
    click_on "Continue"

    assert_selector "h1", text: "Set up two-factor sign-in"
    assert_selector "svg.qr-code"

    fill_in "Code", with: ROTP::TOTP.new(user.reload.otp_secret).now
    click_on "Turn on and continue"

    assert_selector "h1", text: "Save your recovery codes"
    assert_selector ".recovery-codes li", count: 10
    click_on "I've saved them, continue"
    assert_selector "h1", text: "Dashboard"
  end

  test "making new recovery codes from the Security page" do
    user = users(:one)
    sign_in_as user
    click_on "Security"

    # The sign-in code can't be reused, so use the next one
    travel 30.seconds do
      fill_in "Current code from your app", with: ROTP::TOTP.new(user.otp_secret).now
      click_on "Make new recovery codes"
      assert_selector ".recovery-codes li", count: 10
    end
  end
end
