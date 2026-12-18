require "test_helper"

class ApiClientTest < ActiveSupport::TestCase
  test "issue! returns the token once and stores only its digest" do
    client = ApiClient.issue!(name: "Store app", by: users(:one))

    assert_match(/\Aplat_[1-9A-HJ-NP-Za-km-z]{40}\z/, client.token)
    assert_equal ApiClient.digest(client.token), client.token_digest
    assert_nil ApiClient.find(client.id).token
    assert_not_includes ApiClient.connection.select_all("SELECT * FROM api_clients WHERE id = #{client.id}").to_a.to_s, client.token
    assert_equal "plat_••••#{client.token.last(4)}", client.masked_token
  end

  test "authenticate finds active clients only" do
    assert_equal api_clients(:store), ApiClient.authenticate("plat_store-test-token")
    assert_nil ApiClient.authenticate("plat_revoked-token")
    assert_nil ApiClient.authenticate("plat_wrong")
    assert_nil ApiClient.authenticate("")
    assert_nil ApiClient.authenticate(nil)
  end

  test "revoke! is permanent and keeps the record" do
    client = api_clients(:store)
    client.revoke!(by: users(:one))

    assert client.reload.revoked?
    assert_equal users(:one), client.revoked_by
    assert_nil ApiClient.authenticate("plat_store-test-token")
  end

  test "usage is written at most every few minutes" do
    client = api_clients(:store)
    client.record_use!("10.0.0.1")
    first = client.reload.last_used_at

    travel 1.minute do
      client.record_use!("10.0.0.2")
      assert_equal [ first, "10.0.0.1" ], [ client.reload.last_used_at, client.last_used_ip ]
    end

    travel ApiClient::USAGE_UPDATE_INTERVAL + 1.second do
      client.record_use!("10.0.0.2")
      assert_equal "10.0.0.2", client.reload.last_used_ip
    end
  end

  test "inspect hides the digest" do
    assert_not_includes api_clients(:store).inspect, api_clients(:store).token_digest
  end
end
