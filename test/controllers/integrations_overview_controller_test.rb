require "test_helper"

class IntegrationsOverviewControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:one) }

  test "lists every tenant's integrations without secrets" do
    get integrations_path

    assert_response :success
    assert_select "tbody tr", 2
    assert_not_includes response.body, "rzp-secret-value-ABCD1234"
  end

  test "filters by provider" do
    get integrations_path(provider: "sendgrid")

    assert_select "tbody tr", 1
    assert_select "tbody", /SendGrid/
  end
end
