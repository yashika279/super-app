require "test_helper"

class UserTest < ActiveSupport::TestCase
  setup { @user = users(:one) }

  def code_for(user, at: Time.current)
    ROTP::TOTP.new(user.otp_secret).at(at)
  end

  test "downcases and strips email_address" do
    user = User.new(email_address: " DOWNCASED@EXAMPLE.COM ")
    assert_equal("downcased@example.com", user.email_address)
  end

  test "requires a name and a password of at least 12 characters" do
    user = User.new(email_address: "new@example.com", password: "too-short")

    assert_not user.valid?
    assert_includes user.errors[:name], "can't be blank"
    assert user.errors[:password].first.include?("too short")
  end

  test "otp secret is encrypted in the database" do
    raw = User.connection.select_value("SELECT otp_secret FROM users WHERE id = #{@user.id}")

    assert_not_includes raw, @user.otp_secret
    assert_equal "JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP", @user.otp_secret
  end

  test "accepts the current code once and never again" do
    code = code_for(@user)

    assert @user.verify_otp(code)
    assert_not @user.reload.verify_otp(code), "a used code must not work twice"
  end

  test "accepts the previous code but not older or wrong ones" do
    assert_not @user.verify_otp(code_for(@user, at: 2.minutes.ago))
    assert_not @user.verify_otp("000000") if code_for(@user) != "000000"
    assert @user.verify_otp(code_for(@user, at: 30.seconds.ago))
  end

  test "rejects a code older than the last accepted one" do
    assert @user.verify_otp(code_for(@user))
    assert_not @user.verify_otp(code_for(@user, at: 30.seconds.ago))
  end

  test "setup needs a valid code and returns ten recovery codes" do
    user = users(:two)
    user.prepare_two_factor!
    secret = user.otp_secret

    assert_nil user.enable_two_factor!("123456") if code_for(user) != "123456"
    assert_not user.reload.two_factor_enabled?

    codes = user.enable_two_factor!(code_for(user))
    assert user.reload.two_factor_enabled?
    assert_equal secret, user.otp_secret
    assert_equal 10, codes.size
    assert_equal 10, user.recovery_codes.unused.count
  end

  test "prepare keeps the same secret until setup is confirmed" do
    user = users(:two)
    user.prepare_two_factor!
    secret = user.otp_secret
    user.prepare_two_factor!

    assert_equal secret, user.reload.otp_secret
  end

  test "recovery codes work once, ignoring case and spaces, and are stored hashed" do
    code = @user.regenerate_recovery_codes!.first

    assert_not RecoveryCode.exists?(code_digest: code)
    assert @user.consume_recovery_code(" #{code.upcase.tr("-", " ")} ")
    assert_not @user.consume_recovery_code(code)
    assert_equal 9, @user.recovery_codes.unused.count
  end

  test "regenerating replaces all old recovery codes" do
    old = @user.regenerate_recovery_codes!
    new_codes = @user.regenerate_recovery_codes!

    assert_not @user.consume_recovery_code(old.first)
    assert @user.consume_recovery_code(new_codes.first)
  end

  test "reset_two_factor! clears 2FA and signs the user out" do
    @user.regenerate_recovery_codes!
    @user.sessions.create!

    @user.reset_two_factor!

    assert_not @user.reload.two_factor_enabled?
    assert_nil @user.otp_secret
    assert_empty @user.recovery_codes
    assert_empty @user.sessions
  end
end
