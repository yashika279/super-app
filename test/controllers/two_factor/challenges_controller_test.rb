require "test_helper"

class TwoFactor::ChallengesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    post session_path, params: { email_address: @user.email_address, password: PASSWORD }
  end

  test "shows the code form after the password step" do
    get new_two_factor_challenge_path
    assert_response :success
    assert_select "input[name=code][autocomplete=one-time-code]"
  end

  test "a valid code signs in" do
    assert_difference("Session.count", 1) do
      post two_factor_challenge_path, params: { code: current_otp_for(@user) }
    end

    assert_redirected_to root_url
    assert cookies[:session_id].present?
  end

  test "a wrong code does not sign in" do
    wrong = current_otp_for(@user) == "000000" ? "111111" : "000000"

    assert_no_difference("Session.count") do
      post two_factor_challenge_path, params: { code: wrong }
    end

    assert_response :unprocessable_entity
    assert_select ".alert-danger", /didn't work/
  end

  test "a recovery code signs in once" do
    code = @user.regenerate_recovery_codes!.first

    post two_factor_challenge_path, params: { code: code }
    assert_redirected_to root_url
    follow_redirect!
    assert_select ".alert-success", /9 codes left/

    delete session_path
    post session_path, params: { email_address: @user.email_address, password: PASSWORD }
    post two_factor_challenge_path, params: { code: code }
    assert_response :unprocessable_entity
  end

  test "the password step expires after a few minutes" do
    travel Authentication::PENDING_SIGN_IN_TTL + 1.second do
      post two_factor_challenge_path, params: { code: current_otp_for(@user) }
    end

    assert_redirected_to new_session_path
    assert_nil cookies[:session_id]
  end

  test "without the password step there is nothing to answer" do
    reset!

    get new_two_factor_challenge_path
    assert_redirected_to new_session_path
  end

  test "a user without 2FA is sent to setup instead" do
    reset!
    post session_path, params: { email_address: users(:two).email_address, password: PASSWORD }

    get new_two_factor_challenge_path
    assert_redirected_to new_two_factor_setup_path
  end
end
