require "test_helper"

class TwoFactor::SetupsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:two)
    post session_path, params: { email_address: @user.email_address, password: PASSWORD }
  end

  test "shows a QR code for the authenticator app" do
    get new_two_factor_setup_path

    assert_response :success
    assert_select "svg.qr-code"
    assert @user.reload.otp_secret.present?
    assert_not @user.two_factor_enabled?
  end

  test "a valid code turns 2FA on, signs in and shows recovery codes once" do
    get new_two_factor_setup_path

    post two_factor_setup_path, params: { code: current_otp_for(@user) }

    assert_redirected_to recovery_codes_path
    assert @user.reload.two_factor_enabled?
    assert cookies[:session_id].present?

    follow_redirect!
    assert_response :success
    assert_equal "no-store", response.headers["Cache-Control"]
    assert_select ".recovery-codes li", 10
    assert_select ".alert", 0, "the codes must not leak into the flash banner"

    get recovery_codes_path
    assert_redirected_to security_path, "codes are shown only once"
  end

  test "a wrong code leaves 2FA off and does not sign in" do
    get new_two_factor_setup_path
    wrong = current_otp_for(@user) == "000000" ? "111111" : "000000"

    post two_factor_setup_path, params: { code: wrong }

    assert_response :unprocessable_entity
    assert_not @user.reload.two_factor_enabled?
    assert_nil cookies[:session_id]
  end

  test "a user who already has 2FA cannot set it up again" do
    reset!
    post session_path, params: { email_address: users(:one).email_address, password: PASSWORD }

    get new_two_factor_setup_path
    assert_redirected_to new_two_factor_challenge_path
  end
end
