require "test_helper"

class TenantTest < ActiveSupport::TestCase
  def build_tenant(**attrs)
    Tenant.new({ name: "Happy Tails", owner_name: "Asha", owner_email: "asha@example.com" }.merge(attrs))
  end

  test "derives slug and database name from the name and adds a primary subdomain" do
    tenant = build_tenant(name: "Happy Tails & Co!")
    tenant.save!

    assert_equal "happy-tails-co", tenant.slug
    assert_equal "store_happy_tails_co", tenant.database_name
    assert tenant.pending?
    assert_equal [ "happy-tails-co.localhost" ], tenant.domains.map(&:hostname)
    assert tenant.primary_domain.primary?
  end

  test "keeps a slug that was given" do
    assert_equal "tails", build_tenant(slug: " Tails ").tap(&:save!).slug
  end

  test "rejects badly formed, reserved and duplicate slugs" do
    {
      "Bad Slug" => "can only use",
      "-dash" => "can only use",
      "a--b" => "can only use",
      "ab" => "too short",
      "www" => "is reserved",
      "paws-threads" => "has already been taken"
    }.each do |slug, message|
      tenant = build_tenant(slug: slug)
      assert_not tenant.valid?, "#{slug} should be invalid"
      assert tenant.errors[:slug].any? { |error| error.include?(message) }, "#{slug}: #{tenant.errors[:slug]}"
    end
  end

  test "slug and database name can't change after creation" do
    tenant = tenants(:paws)

    assert_raises(ActiveRecord::ReadonlyAttributeError) { tenant.slug = "renamed" }
    assert_raises(ActiveRecord::ReadonlyAttributeError) { tenant.database_name = "store_other" }
  end

  test "must start as pending" do
    tenant = build_tenant(status: "active")

    assert_not tenant.valid?
    assert_includes tenant.errors[:status], "must start as pending"
  end

  test "allowed status change records reason, time and who" do
    tenant = tenants(:paws)

    tenant.change_status!("suspended", reason: "Unpaid invoice", by: users(:one))

    assert tenant.reload.suspended?
    assert_equal "Unpaid invoice", tenant.status_reason
    assert_equal users(:one), tenant.status_changed_by
    assert_in_delta Time.current, tenant.status_changed_at, 5.seconds
  end

  test "suspending, deactivating and archiving need a reason" do
    tenant = tenants(:paws)

    error = assert_raises(ActiveRecord::RecordInvalid) { tenant.change_status!("suspended", reason: " ", by: users(:one)) }
    assert_match "Status reason is required", error.message
    assert tenants(:paws).reload.active?
  end

  test "activating needs no reason" do
    tenants(:books).change_status!("active", reason: "", by: users(:one))
    assert tenants(:books).reload.active?
  end

  test "blocks status changes that skip the lifecycle" do
    tenant = tenants(:paws)

    error = assert_raises(ActiveRecord::RecordInvalid) { tenant.change_status!("archived", reason: "Closing", by: users(:one)) }
    assert_match "can't change from active to archived", error.message
  end

  test "archived is final" do
    tenant = tenants(:paws)
    tenant.change_status!("deactivated", reason: "Contract ended", by: users(:one))
    tenant.change_status!("archived", reason: "Contract ended", by: users(:one))

    assert_empty tenant.manual_status_changes
    assert_raises(ActiveRecord::RecordInvalid) { tenant.change_status!("active", reason: "", by: users(:one)) }
  end

  test "unknown statuses are rejected, also by the database" do
    tenant = tenants(:paws)
    tenant.status = "frozen"
    assert_not tenant.valid?

    assert_raises(ActiveRecord::StatementInvalid) { tenant.update_column(:status, "frozen") }
  end

  test "staff can't pick system-only statuses" do
    assert_empty build_tenant.manual_status_changes # new stores open only through "Set up store"
    assert_equal %w[suspended deactivated], tenants(:paws).manual_status_changes
  end

  test "a new tenant can't be activated without being set up" do
    tenant = Tenant.create!(name: "Happy Tails", owner_name: "Asha", owner_email: "asha@example.com")

    error = assert_raises(ActiveRecord::RecordInvalid) { tenant.change_status!("active", reason: nil, by: users(:one)) }
    assert_match "can't change from pending to active", error.message
  end

  test "provisioning: pending -> provisioning -> active, or back to pending with the error" do
    tenant = Tenant.create!(name: "Happy Tails", owner_name: "Asha", owner_email: "asha@example.com")

    assert tenant.start_provisioning!(by: users(:one))
    assert tenant.reload.provisioning?
    assert_not tenant.start_provisioning!(by: users(:one)), "a second click does nothing"

    tenant.provisioning_failed!("permission denied to create database")
    assert tenant.reload.pending?
    assert tenant.setup_failed?
    assert_equal "Setup failed: permission denied to create database", tenant.status_reason

    tenant.start_provisioning!(by: users(:one))
    tenant.finish_provisioning!
    assert tenant.reload.active?
    assert_nil tenant.status_reason
    assert_not tenant.setup_failed?
  end

  test "search matches name, slug and any domain, treating % literally" do
    assert_equal [ tenants(:paws) ], Tenant.search("PAWS").to_a
    assert_equal [ tenants(:books) ], Tenant.search("corner-b").to_a
    assert_equal [ tenants(:paws) ], Tenant.search("shop.pawsand").to_a
    assert_empty Tenant.search("%")
  end
end
