require "test_helper"

# Sign-in events in the activity log.
class SignInAuditTest < ActionDispatch::IntegrationTest
  setup { @user = users(:one) }

  def last_event
    AuditEvent.newest_first.first
  end

  def wrong_code_for(user)
    current_otp_for(user) == "000000" ? "111111" : "000000"
  end

  test "a successful sign-in is logged with how the code was checked" do
    assert_no_difference("AuditEvent.count") do # the password alone isn't a sign-in
      post session_path, params: { email_address: @user.email_address, password: PASSWORD }
    end

    post two_factor_challenge_path, params: { code: current_otp_for(@user) }

    assert_equal [ "auth.signed_in", @user, { "method" => "authenticator app" } ], [ last_event.action, last_event.user, last_event.details ]
    assert_equal "127.0.0.1", last_event.ip_address
  end

  test "a recovery code sign-in says so" do
    code = @user.regenerate_recovery_codes!.first
    post session_path, params: { email_address: @user.email_address, password: PASSWORD }
    post two_factor_challenge_path, params: { code: code }

    assert_equal({ "method" => "recovery code" }, last_event.details)
  end

  test "wrong passwords are logged without what was typed" do
    post session_path, params: { email_address: @user.email_address, password: "my-wrong-password" }
    assert_equal [ "auth.sign_in_failed", @user, { "stage" => "password" } ], [ last_event.action, last_event.user, last_event.details ]

    post session_path, params: { email_address: "nobody@example.com", password: "my-wrong-password" }
    assert_equal [ nil, "Unknown email" ], [ last_event.user, last_event.actor_name ]
    assert_not_includes AuditEvent.pluck(:details, :subject).to_json, "my-wrong-password"
    assert_not_includes AuditEvent.pluck(:details, :subject, :actor_name).to_json, "nobody@example.com"
  end

  test "wrong codes are logged" do
    post session_path, params: { email_address: @user.email_address, password: PASSWORD }
    post two_factor_challenge_path, params: { code: wrong_code_for(@user) }

    assert_equal [ "auth.sign_in_failed", { "stage" => "code" } ], [ last_event.action, last_event.details ]
  end

  test "first-time 2FA setup is logged" do
    user = users(:two)
    post session_path, params: { email_address: user.email_address, password: PASSWORD }
    get new_two_factor_setup_path
    post two_factor_setup_path, params: { code: current_otp_for(user) }

    assert_equal %w[auth.two_factor_enabled auth.signed_in], AuditEvent.where(user: user).order(:id).pluck(:action)
  end

  test "signing out and making new recovery codes are logged" do
    sign_in_as @user

    post recovery_codes_path, params: { code: current_otp_for(@user) }
    assert_equal "auth.recovery_codes_regenerated", last_event.action

    delete session_path
    assert_equal [ "auth.signed_out", @user ], [ last_event.action, last_event.user ]
  end
end
