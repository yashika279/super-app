require "test_helper"

class TenantsControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:one) }

  test "requires sign-in" do
    sign_out
    get tenants_path
    assert_redirected_to new_session_path
  end

  test "lists tenants with status tabs" do
    get tenants_path

    assert_response :success
    assert_select "tbody tr", 2
    assert_select ".status-tabs .nav-link.active", /All\s+2/
    assert_select ".status-tabs .nav-link", /Suspended\s+1/
  end

  test "filters by status and searches" do
    get tenants_path(status: "suspended")
    assert_select "tbody tr", 1
    assert_select "tbody", /Corner Books/

    get tenants_path(q: "pawsandthreads")
    assert_select "tbody tr", 1
    assert_select "tbody", /Paws &amp; Threads|Paws & Threads/

    get tenants_path(q: "nothing-like-this")
    assert_select "h2", "No matching tenants"
  end

  test "creates a pending tenant with a default domain" do
    assert_difference [ "Tenant.count", "TenantDomain.count" ], 1 do
      post tenants_path, params: { tenant: { name: "Happy Tails", slug: "", owner_name: "Asha", owner_email: "asha@example.com" } }
    end

    tenant = Tenant.find_by!(slug: "happy-tails")
    assert_redirected_to tenant_path(tenant)
    assert tenant.pending?
    assert_equal "happy-tails.localhost", tenant.primary_domain.hostname
  end

  test "can't create a tenant with a status other than pending" do
    post tenants_path, params: { tenant: { name: "Happy Tails", owner_name: "Asha", owner_email: "asha@example.com", status: "active" } }

    assert Tenant.find_by!(slug: "happy-tails").pending?
  end

  test "shows errors for an invalid tenant" do
    assert_no_difference "Tenant.count" do
      post tenants_path, params: { tenant: { name: "", slug: "www", owner_name: "", owner_email: "nope" } }
    end

    assert_response :unprocessable_entity
    assert_select ".alert-danger li", minimum: 3
  end

  test "shows a tenant with its domains and allowed status changes" do
    get tenant_path(tenants(:paws))

    assert_response :success
    assert_select "h1", /Paws & Threads/
    assert_select "#domains li", 2
    assert_select "#status input[type=radio]", 2
    assert_select "#status input[value=archived]", 0
  end

  test "updates details but never the slug" do
    tenant = tenants(:paws)

    patch tenant_path(tenant), params: { tenant: { name: "Paws and Threads", slug: "renamed", notes: "VIP" } }

    assert_redirected_to tenant_path(tenant)
    tenant.reload
    assert_equal "Paws and Threads", tenant.name
    assert_equal "paws-threads", tenant.slug
    assert_equal "VIP", tenant.notes
  end

  test "unknown tenants are not found" do
    get tenant_path("no-such-tenant")
    assert_response :not_found
  end
end
