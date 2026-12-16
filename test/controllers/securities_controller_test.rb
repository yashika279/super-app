require "test_helper"

class SecuritiesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as(@user)
  end

  test "shows 2FA status and remaining recovery codes" do
    @user.regenerate_recovery_codes!

    get security_path

    assert_response :success
    assert_select "h1", "Security"
    assert_match "10 unused codes left", response.body
  end

  test "making new recovery codes needs a current code" do
    old = @user.regenerate_recovery_codes!

    post recovery_codes_path, params: { code: "not-a-code" }
    assert_redirected_to security_path
    assert @user.consume_recovery_code(old.first), "old codes still work after a failed attempt"

    post recovery_codes_path, params: { code: current_otp_for(@user) }
    assert_redirected_to recovery_codes_path
    follow_redirect!
    assert_equal "no-store", response.headers["Cache-Control"]
    assert_select ".recovery-codes li", 10
    assert_not @user.consume_recovery_code(old.second), "old codes are replaced"
  end

  test "the recovery codes page has nothing to show without fresh codes" do
    get recovery_codes_path
    assert_redirected_to security_path
  end
end
