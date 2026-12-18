require "test_helper"

class IntegrationTest < ActiveSupport::TestCase
  setup { @razorpay = integrations(:paws_razorpay) }

  def build(provider, **attrs)
    tenants(:books).integrations.build(provider: provider, **attrs)
  end

  test "every catalog provider has at least one required secret" do
    IntegrationProvider.all.each do |provider|
      assert provider.secret_fields.any?(&:required), "#{provider.key} has no required secret"
    end
  end

  test "secrets are encrypted in the database" do
    raw = Integration.connection.select_value("SELECT credentials FROM integrations WHERE id = #{@razorpay.id}")

    assert_not_includes raw, "rzp-secret-value-ABCD1234"
    assert_not_includes raw, "key_secret"
  end

  test "secrets don't show up in inspect" do
    assert_no_match "ABCD1234", @razorpay.inspect
    assert_no_match "ABCD1234", @razorpay.attributes_for_inspect.to_s if @razorpay.respond_to?(:attributes_for_inspect)
  end

  test "views only get masked secrets; short ones reveal nothing" do
    assert_equal "•••• 1234", @razorpay.masked_secret("key_secret")
    assert_equal "••••", @razorpay.masked_secret("webhook_secret")
    assert_nil @razorpay.masked_secret("nonexistent")
    assert_not @razorpay.respond_to?(:secrets), "plain secrets must not be reachable from views"
  end

  test "blank secrets keep the saved ones; new values replace them and record who and when" do
    @razorpay.assign_secrets({ "key_secret" => "", "webhook_secret" => "  " }, by: users(:two))
    assert_not @razorpay.changed?

    @razorpay.assign_secrets({ "key_secret" => " new-secret-value-ZZZZ9999 " }, by: users(:two))
    @razorpay.save!

    @razorpay.reload
    assert_equal "•••• 9999", @razorpay.masked_secret("key_secret")
    assert @razorpay.secret_present?("webhook_secret"), "untouched secrets are kept"
    assert_equal users(:two), @razorpay.credentials_updated_by
    assert_in_delta Time.current, @razorpay.credentials_updated_at, 5.seconds
  end

  test "re-entering the same secret doesn't count as a change" do
    @razorpay.assign_secrets({ "key_secret" => "rzp-secret-value-ABCD1234" }, by: users(:two))
    assert_not @razorpay.changed?
  end

  test "ignores fields the provider doesn't define" do
    integration = build("razorpay", settings: { "key_id" => " rzp_live_X ", "evil" => "x" })
    integration.assign_secrets({ "key_secret" => "a-long-secret-value-1", "password" => "x" }, by: nil)
    integration.save!

    assert_equal({ "key_id" => "rzp_live_X" }, integration.reload.settings)
    assert_not integration.secret_present?("password")
  end

  test "required fields and formats are checked" do
    integration = build("twilio", settings: { "account_sid" => "AC123", "from_number" => "98123" })

    assert_not integration.valid?
    assert_includes integration.errors.full_messages, "Auth token is required"
    assert integration.errors.full_messages.any? { |m| m.start_with?("From number must be a phone number") }
  end

  test "one integration per provider per tenant, and only known providers" do
    assert_not build("razorpay").tap { |i| i.tenant = tenants(:paws) }.valid?
    assert_not build("paypal").valid?
  end

  test "status helpers" do
    assert @razorpay.complete?
    assert_not @razorpay.test_mode?
    assert build("razorpay", settings: { "key_id" => "rzp_test_1" }).tap(&:valid?).test_mode?
  end
end
