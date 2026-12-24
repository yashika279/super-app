require "test_helper"

class ProvisionTenantJobTest < ActiveJob::TestCase
  setup do
    @original = StoreClient.transport
    Rails.configuration.x.store.provisioning_token = "shared-token"
    @tenant = Tenant.create!(name: "Happy Tails", owner_name: "Asha", owner_email: "asha@example.com")
    @tenant.start_provisioning!(by: users(:one))
  end

  teardown do
    StoreClient.transport = @original
    Rails.configuration.x.store.provisioning_token = nil
  end

  test "a successful setup makes the store active, logged as Provisioning" do
    StoreClient.transport = ->(*) { [ 200, { "steps" => { "database" => "created", "owner" => "created" } } ] }

    ProvisionTenantJob.perform_now(@tenant)

    assert @tenant.reload.active?
    event = AuditEvent.newest_first.first
    assert_equal [ "tenant.status_changed", "Provisioning", "active" ], [ event.action, event.actor_name, event.details["to"] ]
  end

  test "a failed setup goes back to pending with the store's error" do
    StoreClient.transport = ->(*) { [ 422, { "error" => "permission denied to create database" } ] }

    ProvisionTenantJob.perform_now(@tenant)

    assert @tenant.reload.setup_failed?
    assert_match "permission denied", @tenant.status_reason
  end

  test "does nothing for a tenant that isn't being set up" do
    StoreClient.transport = ->(*) { flunk "should not call the store" }

    ProvisionTenantJob.perform_now(tenants(:paws))

    assert tenants(:paws).reload.active?
  end
end
