require "test_helper"

class Tenants::DomainsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    @tenant = tenants(:paws)
  end

  test "adds a custom domain" do
    assert_difference "@tenant.domains.count", 1 do
      post tenant_domains_path(@tenant), params: { tenant_domain: { hostname: "https://Store.Example.org/" } }
    end

    assert_redirected_to tenant_path(@tenant)
    assert @tenant.domains.exists?(hostname: "store.example.org", primary: false)
  end

  test "refuses a domain another tenant uses" do
    assert_no_difference "TenantDomain.count" do
      post tenant_domains_path(tenants(:books)), params: { tenant_domain: { hostname: "paws-threads.localhost" } }
    end

    follow_redirect!
    assert_select ".alert-danger", /already used/
  end

  test "makes a domain primary" do
    patch make_primary_tenant_domain_path(@tenant, tenant_domains(:paws_custom))

    assert_redirected_to tenant_path(@tenant)
    assert_equal tenant_domains(:paws_custom), @tenant.reload.primary_domain
  end

  test "removes a non-primary domain but not the primary one" do
    delete tenant_domain_path(@tenant, tenant_domains(:paws_default))
    assert TenantDomain.exists?(tenant_domains(:paws_default).id)

    delete tenant_domain_path(@tenant, tenant_domains(:paws_custom))
    assert_not TenantDomain.exists?(tenant_domains(:paws_custom).id)
  end

  test "can't touch another tenant's domain" do
    delete tenant_domain_path(@tenant, tenant_domains(:books_default))

    assert_response :not_found
    assert TenantDomain.exists?(tenant_domains(:books_default).id)
  end
end
