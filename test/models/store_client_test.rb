require "test_helper"

class StoreClientTest < ActiveSupport::TestCase
  setup do
    @original = StoreClient.transport
    @calls = []
    Rails.configuration.x.store.url = "http://store.internal/"
    Rails.configuration.x.store.provisioning_token = "shared-token"
  end

  teardown do
    StoreClient.transport = @original
    Rails.configuration.x.store.provisioning_token = nil
  end

  def answer(status, body = nil, &block)
    StoreClient.transport = block || ->(url, token) { @calls << [ url, token ]; [ status, body ] }
  end

  test "posts to the store's provisioning endpoint with the shared token" do
    answer 200, { "slug" => "paws-threads", "steps" => { "database" => "created" } }

    assert_equal({ "database" => "created" }, StoreClient.provision(tenants(:paws)))
    assert_equal [ [ "http://store.internal/internal/tenants/paws-threads/provision", "shared-token" ] ], @calls
  end

  test "the store's error message is passed on" do
    answer 422, { "error" => "PG::InsufficientPrivilege: permission denied to create database" }

    error = assert_raises(StoreClient::Error) { StoreClient.provision(tenants(:paws)) }
    assert_match "permission denied", error.message
  end

  test "other answers and network errors become StoreClient::Error" do
    answer 401
    assert_raises(StoreClient::Error) { StoreClient.provision(tenants(:paws)) }

    answer(nil) { |*| raise Errno::ECONNREFUSED }
    error = assert_raises(StoreClient::Error) { StoreClient.provision(tenants(:paws)) }
    assert_match "couldn't reach the store app", error.message
  end

  test "refuses to call without a token" do
    Rails.configuration.x.store.provisioning_token = nil
    answer(nil) { |*| flunk "should not call the store" }

    assert_raises(StoreClient::Error) { StoreClient.provision(tenants(:paws)) }
  end
end
