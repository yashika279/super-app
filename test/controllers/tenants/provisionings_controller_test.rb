require "test_helper"

class Tenants::ProvisioningsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    sign_in_as users(:one)
    @tenant = Tenant.create!(name: "Happy Tails", owner_name: "Asha", owner_email: "asha@example.com")
  end

  test "requires sign-in" do
    sign_out
    post tenant_provisioning_path(@tenant)
    assert_redirected_to new_session_path
  end

  test "pending page offers to set up the store" do
    get tenant_path(@tenant)
    assert_select "#status form[action=?] button", tenant_provisioning_path(@tenant), text: "Set up store"
    assert_select "#status input[type=radio]", 0
  end

  test "set up store starts provisioning in the background" do
    assert_enqueued_with(job: ProvisionTenantJob, args: [ @tenant ]) do
      post tenant_provisioning_path(@tenant)
    end

    assert_redirected_to tenant_path(@tenant)
    assert @tenant.reload.provisioning?
    assert_equal users(:one), @tenant.status_changed_by

    get tenant_path(@tenant)
    assert_select "#provisioning-progress", /Setting up the store/
    assert_select "meta[http-equiv=refresh]"
    assert_select "#status form", 0
  end

  test "can't set up a store twice" do
    assert_no_enqueued_jobs do
      post tenant_provisioning_path(tenants(:paws))
    end
    assert_equal "Paws & Threads is active, so it can't be set up again.", flash[:alert]
  end

  test "a failed setup shows the error and lets staff try again" do
    @tenant.start_provisioning!(by: users(:one))
    @tenant.provisioning_failed!("couldn't reach the store app (Errno::ECONNREFUSED)")

    get tenant_path(@tenant)
    assert_select "#status .alert-danger", /couldn't reach the store app/
    assert_select "#status button", "Try setting up again"
  end
end
