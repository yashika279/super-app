require "test_helper"

class Tenants::IntegrationsControllerTest < ActionDispatch::IntegrationTest
  SECRETS = %w[rzp-secret-value-ABCD1234 SG.sendgrid-api-key-WXYZ9876].freeze

  setup do
    sign_in_as users(:one)
    @tenant = tenants(:paws)
  end

  def assert_no_secrets_in_page
    SECRETS.each { |secret| assert_not_includes response.body, secret }
  end

  test "requires sign-in" do
    sign_out
    get edit_tenant_integration_path(@tenant, "razorpay")
    assert_redirected_to new_session_path
  end

  test "tenant page lists integrations with masked keys only" do
    get tenant_path(@tenant)

    assert_select "#integrations .integration-list > li", 2
    assert_select "#integrations", /•••• 1234/
    assert_no_secrets_in_page
  end

  test "edit form never contains saved secrets" do
    get edit_tenant_integration_path(@tenant, "razorpay")

    assert_response :success
    assert_select "input[name='integration[settings][key_id]'][value=rzp_live_PAWS1234]"
    assert_select "input[type=password][name='integration[credentials][key_secret]']:not([value])"
    assert_select "input[name='integration[credentials][key_secret]'][placeholder*='•••• 1234']"
    assert_no_secrets_in_page
  end

  test "adds an integration" do
    assert_difference "@tenant.integrations.count", 1 do
      post tenant_integrations_path(@tenant), params: { integration: {
        provider: "twilio", enabled: "1",
        settings: { account_sid: "AC0123", from_number: "+919812345678" },
        credentials: { auth_token: "twilio-auth-token-0000" }
      } }
    end

    assert_redirected_to tenant_path(@tenant, anchor: "integrations")
    twilio = @tenant.integrations.find_by!(provider: "twilio")
    assert twilio.complete?
    assert_equal users(:one), twilio.credentials_updated_by
  end

  test "shows errors for an incomplete integration without echoing secrets" do
    post tenant_integrations_path(@tenant), params: { integration: {
      provider: "twilio", settings: { account_sid: "AC0123", from_number: "bad" },
      credentials: { auth_token: "typed-but-form-failed-7777" }
    } }

    assert_response :unprocessable_entity
    assert_select ".alert-danger", /From number must be a phone number/
    assert_not_includes response.body, "typed-but-form-failed-7777"
  end

  test "new redirects to edit when the provider is already added" do
    get new_tenant_integration_path(@tenant, provider: "razorpay")
    assert_redirected_to edit_tenant_integration_path(@tenant, "razorpay")
  end

  test "updating with blank secrets keeps them" do
    patch tenant_integration_path(@tenant, "razorpay"), params: { integration: {
      enabled: "0", settings: { key_id: "rzp_live_NEW" }, credentials: { key_secret: "", webhook_secret: "" }
    } }

    razorpay = integrations(:paws_razorpay).reload
    assert_redirected_to tenant_path(@tenant, anchor: "integrations")
    assert_not razorpay.enabled?
    assert_equal "rzp_live_NEW", razorpay.settings["key_id"]
    assert_equal "•••• 1234", razorpay.masked_secret("key_secret")
  end

  test "removing deletes the keys" do
    assert_difference "Integration.count", -1 do
      delete tenant_integration_path(@tenant, "razorpay")
    end
    assert_redirected_to tenant_path(@tenant, anchor: "integrations")
  end

  test "secrets are filtered from logs" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    filtered = filter.filter("integration" => { "credentials" => { "key_secret" => "abc" }, "settings" => { "key_id" => "rzp" } })

    assert_equal "[FILTERED]", filtered.dig("integration", "credentials")
    assert_equal "rzp", filtered.dig("integration", "settings", "key_id")
  end
end
