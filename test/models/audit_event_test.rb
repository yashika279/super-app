require "test_helper"

class AuditEventTest < ActiveSupport::TestCase
  setup do
    Current.session = users(:one).sessions.create!
    Current.ip_address = "198.51.100.4"
    Current.request_id = "req-123"
  end

  def events_for(tenant)
    AuditEvent.where(tenant: tenant).order(:id).where.not(id: audit_events.map(&:id))
  end

  test "record! stores who did it and the request details" do
    event = AuditEvent.record!("auth.signed_out")

    assert_equal users(:one), event.user
    assert_equal "Asha Rao", event.actor_name
    assert_equal "198.51.100.4", event.ip_address
    assert_equal "req-123", event.request_id
  end

  test "with nobody signed in the actor is the system, or the name set for the task" do
    Current.session = nil
    assert_equal "System", AuditEvent.record!("auth.signed_out").actor_name

    Current.actor_name = "Terminal (deploy)"
    assert_equal "Terminal (deploy)", AuditEvent.record!("auth.signed_out").actor_name
  end

  test "unknown actions are refused" do
    assert_raises(ActiveRecord::RecordInvalid) { AuditEvent.record!("tenant.exploded") }
  end

  test "events can't be changed or deleted" do
    event = audit_events(:paws_created)

    assert_raises(ActiveRecord::ReadOnlyRecord) { event.update!(actor_name: "Someone else") }
    assert_raises(ActiveRecord::ReadOnlyRecord) { event.destroy }
  end

  test "category filter" do
    assert_equal %w[auth.signed_in], AuditEvent.in_category("sign_ins").pluck(:action)
    assert_equal %w[tenant.created tenant.status_changed].sort, AuditEvent.in_category("tenants").pluck(:action).sort
    assert_empty AuditEvent.in_category("integrations")
  end

  test "adding a tenant logs it and its default domain" do
    tenant = Tenant.create!(name: "Happy Tails", owner_name: "Riya", owner_email: "riya@example.com")

    assert_equal [ [ "tenant.created", "Happy Tails" ], [ "domain.added", "happy-tails.localhost" ] ],
                 events_for(tenant).pluck(:action, :subject)
  end

  test "editing details logs old and new values; saving unchanged logs nothing" do
    tenant = tenants(:paws)

    assert_no_difference("AuditEvent.count") { tenant.update!(name: tenant.name) }
    tenant.update!(owner_name: "Riya M.", notes: "Pays yearly")

    event = events_for(tenant).sole
    assert_equal "tenant.updated", event.action
    assert_equal({ "Owner name" => [ "Riya Mehta", "Riya M." ], "Notes" => [ nil, "Pays yearly" ] }, event.changes_list)
  end

  test "status changes log from, to and the reason" do
    tenant = tenants(:paws)
    tenant.change_status!("suspended", reason: "Unpaid invoice", by: users(:one))

    event = events_for(tenant).sole
    assert_equal "tenant.status_changed", event.action
    assert_equal({ "from" => "active", "to" => "suspended", "reason" => "Unpaid invoice" }, event.details)
  end

  test "domain added, made primary and removed" do
    tenant = tenants(:paws)
    domain = tenant.domains.create!(hostname: "shop.paws.example")
    domain.make_primary!
    tenant_domains(:paws_default).reload.destroy!

    assert_equal %w[domain.added domain.made_primary domain.removed], events_for(tenant).pluck(:action)
    assert_equal %w[shop.paws.example shop.paws.example paws-threads.localhost], events_for(tenant).pluck(:subject)
  end

  test "integration changes log setting values and secret names, never secret values" do
    tenant = tenants(:books)
    integration = tenant.integrations.build(provider: "razorpay", settings: { "key_id" => "rzp_test_1" })
    integration.assign_secrets({ "key_secret" => "very-secret-value-0001" }, by: users(:one))
    integration.save!

    integration.assign_secrets({ "key_secret" => "very-secret-value-0001" }, by: users(:one)) # same value
    assert_no_difference("AuditEvent.count") { integration.save! }

    integration.assign_secrets({ "key_secret" => "very-secret-value-0002", "webhook_secret" => "hook-secret-0003" }, by: users(:one))
    integration.update!(settings: { "key_id" => "rzp_live_1" })
    integration.destroy!

    added, updated, removed = events_for(tenant).to_a
    assert_equal %w[integration.added integration.updated integration.removed], [ added, updated, removed ].map(&:action)
    assert_equal({ "Key ID" => [ nil, "rzp_test_1" ] }, added.changes_list)
    assert_equal [ "Key secret" ], added.details["secrets_changed"]
    assert_equal({ "Key ID" => [ "rzp_test_1", "rzp_live_1" ] }, updated.changes_list)
    assert_equal [ "Key secret", "Webhook secret" ], updated.details["secrets_changed"]
    assert_equal "Razorpay", removed.subject

    logged = events_for(tenant).pluck(:details).to_json
    %w[very-secret-value hook-secret-0003].each { |secret| assert_not_includes logged, secret }
  end

  test "turning an integration off is logged" do
    integrations(:paws_razorpay).update!(enabled: false)

    assert_equal({ "Enabled" => [ true, false ] }, AuditEvent.newest_first.first.changes_list)
  end

  test "long values are shortened" do
    tenants(:paws).update!(notes: "x" * 1000)

    assert_equal AuditEvent::MAX_VALUE_LENGTH, events_for(tenants(:paws)).sole.changes_list["Notes"].last.length
  end
end
