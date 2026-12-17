require "test_helper"

class Tenants::StatusChangesControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    @tenant = tenants(:paws)
  end

  test "suspends with a reason and records who did it" do
    post tenant_status_changes_path(@tenant), params: { status: "suspended", reason: "Unpaid invoice" }

    assert_redirected_to tenant_path(@tenant)
    assert @tenant.reload.suspended?
    assert_equal users(:one), @tenant.status_changed_by
    follow_redirect!
    assert_select ".alert-success", /now suspended/
  end

  test "refuses to suspend without a reason" do
    post tenant_status_changes_path(@tenant), params: { status: "suspended", reason: "" }

    assert @tenant.reload.active?
    follow_redirect!
    assert_select ".alert-danger", /reason is required/
  end

  test "refuses changes that skip the lifecycle or are system-only" do
    %w[archived provisioning pending bogus].each do |status|
      post tenant_status_changes_path(@tenant), params: { status: status, reason: "x" }
      assert @tenant.reload.active?, "should not move to #{status}"
    end
  end

  test "staff can't start provisioning by hand" do
    pending = Tenant.create!(name: "Happy Tails", owner_name: "Asha", owner_email: "asha@example.com")

    post tenant_status_changes_path(pending), params: { status: "provisioning", reason: "x" }

    assert pending.reload.pending?
  end
end
