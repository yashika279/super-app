require "test_helper"

class TenantDomainTest < ActiveSupport::TestCase
  setup { @tenant = tenants(:paws) }

  test "normalizes pasted URLs to a bare hostname" do
    assert_equal "shop.example.com", TenantDomain.new(hostname: " HTTPS://Shop.Example.com:443/path?x=1 ").hostname
    assert_equal "shop.example.com", TenantDomain.new(hostname: "shop.example.com.").hostname
  end

  test "rejects things that aren't domain names" do
    [ "localhost", "no spaces.com", "-bad.example.com", "under_score.example.com", "#{"a" * 64}.com" ].each do |hostname|
      assert_not @tenant.domains.build(hostname: hostname).valid?, "#{hostname} should be invalid"
    end
  end

  test "a hostname belongs to only one tenant" do
    domain = tenants(:books).domains.build(hostname: "Shop.PawsAndThreads.example")

    assert_not domain.valid?
    assert_includes domain.errors[:hostname], "is already used by a tenant"
  end

  test "make_primary! moves the primary flag" do
    custom = tenant_domains(:paws_custom)

    custom.make_primary!

    assert custom.reload.primary?
    assert_not tenant_domains(:paws_default).reload.primary?
    assert_equal custom, @tenant.reload.primary_domain
  end

  test "the database allows only one primary per tenant" do
    assert_raises(ActiveRecord::RecordNotUnique) { tenant_domains(:paws_custom).update_column(:primary, true) }
  end

  test "the primary domain can't be removed" do
    primary = tenant_domains(:paws_default)

    assert_not primary.destroy
    assert TenantDomain.exists?(primary.id)
    assert tenant_domains(:paws_custom).destroy
  end
end
