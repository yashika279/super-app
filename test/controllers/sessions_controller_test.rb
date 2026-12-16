require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  setup { @user = users(:one) }

  test "new" do
    get new_session_path
    assert_response :success
  end

  test "a correct password alone does not sign in; it asks for a code" do
    post session_path, params: { email_address: @user.email_address, password: PASSWORD }

    assert_redirected_to new_two_factor_challenge_path
    assert_nil cookies[:session_id]
    assert_no_difference("Session.count") { get root_path }
    assert_redirected_to new_session_path
  end

  test "a user without 2FA is sent to set it up" do
    post session_path, params: { email_address: users(:two).email_address, password: PASSWORD }

    assert_redirected_to new_two_factor_setup_path
    assert_nil cookies[:session_id]
  end

  test "create with invalid credentials" do
    post session_path, params: { email_address: @user.email_address, password: "wrong" }

    assert_redirected_to new_session_path
    assert_nil cookies[:session_id]

    get new_two_factor_challenge_path
    assert_redirected_to new_session_path
  end

  test "destroy" do
    sign_in_as(@user)

    assert_difference("Session.count", -1) { delete session_path }

    assert_redirected_to new_session_path
    assert_empty cookies[:session_id]
  end

  test "pages require sign-in and return there afterwards" do
    get security_path
    assert_redirected_to new_session_path

    post session_path, params: { email_address: @user.email_address, password: PASSWORD }
    post two_factor_challenge_path, params: { code: current_otp_for(@user) }

    assert_redirected_to security_url
  end

  test "sessions expire after their lifetime" do
    sign_in_as(@user)
    get root_path
    assert_response :success

    travel Session::LIFETIME + 1.minute do
      get root_path
      assert_redirected_to new_session_path
    end
  end
end
