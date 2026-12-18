require "test_helper"

class ApiClientsControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:one) }

  test "requires sign-in" do
    sign_out
    get api_clients_path
    assert_redirected_to new_session_path
  end

  test "lists clients with masked tokens" do
    get api_clients_path

    assert_select "tbody tr", 2
    assert_select "##{dom_id(api_clients(:old_store))}", /Revoked/
    assert_select "##{dom_id(api_clients(:store))} button", "Revoke"
  end

  test "creating shows the token once, then never again" do
    assert_difference("ApiClient.count") do
      post api_clients_path, params: { api_client: { name: "Store app (production)" } }
    end
    follow_redirect!

    token = css_select("#new-token code").last.text
    assert_equal ApiClient.digest(token), ApiClient.last.token_digest
    assert_equal "no-store", response.headers["Cache-Control"]

    get api_clients_path
    assert_select "#new-token", 0
    assert_not_includes response.body, token

    event = AuditEvent.newest_first.first
    assert_equal [ "api_client.created", "Store app (production)" ], [ event.action, event.subject ]
    assert_not_includes event.details.to_json, token
  end

  test "a name is required" do
    assert_no_difference("ApiClient.count") { post api_clients_path, params: { api_client: { name: " " } } }
    assert_response :unprocessable_entity
  end

  test "revoking stops the token and is logged" do
    delete api_client_path(api_clients(:store))

    assert_redirected_to api_clients_path
    assert api_clients(:store).reload.revoked?
    assert_equal "api_client.revoked", AuditEvent.newest_first.first.action

    get api_v1_tenants_path, headers: { "Authorization" => "Bearer plat_store-test-token" }
    assert_response :unauthorized
  end
end
