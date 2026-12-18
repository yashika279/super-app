require "test_helper"

class AuditEventsControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:one) }

  test "requires sign-in" do
    sign_out
    get audit_events_path
    assert_redirected_to new_session_path
  end

  test "lists events newest first" do
    get audit_events_path

    assert_response :success
    assert_select ".audit-event", 3
    assert_select ".audit-event:first-child", /Signed in · with authenticator app/
    assert_select ".audit-event:last-child", /Added tenant · Paws & Threads/
    assert_select ".audit-event", /Changed tenant status · Corner Books · Active → Suspended/
    assert_select ".audit-event", /Reason: Unpaid invoice/
  end

  test "filters by category, tenant and user" do
    get audit_events_path(category: "sign_ins")
    assert_select ".audit-event", 1

    get audit_events_path(tenant: tenants(:books).slug)
    assert_select ".audit-event", 1
    assert_select ".audit-event", /Corner Books/

    get audit_events_path(user: users(:two).id)
    assert_select ".audit-event", 0
    assert_select "h2", "No activity yet"
  end

  test "pages through older events" do
    60.times { AuditEvent.record!("auth.signed_out") }

    get audit_events_path
    assert_select ".audit-event", AuditEventsController::PER_PAGE
    older = css_select("a").find { it.text == "Older activity" }
    assert older

    get older["href"]
    assert_select ".audit-event", 63 - AuditEventsController::PER_PAGE
    assert_select "a", text: "Older activity", count: 0
  end

  test "changes made in the console are logged with who made them and shown on the tenant page" do
    patch tenant_path(tenants(:paws)), params: { tenant: { owner_name: "Riya M." } }

    event = AuditEvent.newest_first.first
    assert_equal [ "tenant.updated", users(:one), "127.0.0.1" ], [ event.action, event.user, event.ip_address ]

    get tenant_path(tenants(:paws))
    assert_select "#activity .audit-event", 2
    assert_select "#activity", /Owner name: Riya Mehta → Riya M\./
  end

  test "new integration keys show only that they changed" do
    patch tenant_integration_path(tenants(:paws), "razorpay"),
          params: { integration: { settings: { key_id: "rzp_live_1" }, credentials: { key_secret: "brand-new-secret-9999" } } }

    get audit_events_path
    assert_select ".audit-event", /New value for Key secret/
    assert_not_includes response.body, "brand-new-secret-9999"
    assert_not_includes AuditEvent.pluck(:details).to_json, "brand-new-secret-9999"
  end
end
