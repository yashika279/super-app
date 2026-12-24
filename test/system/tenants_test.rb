require "application_system_test_case"

class TenantsTest < ApplicationSystemTestCase
  setup { sign_in_as users(:one) }

  test "add a tenant, then suspend it" do
    click_on "Tenants"
    click_on "New tenant"

    fill_in "Store name", with: "Happy Tails & Co"
    assert_field "Slug", with: "happy-tails-co" # suggested as you type
    fill_in "tenant_owner_name", with: "Asha Rao"
    fill_in "tenant_owner_email", with: "asha@happytails.example"
    click_on "Add tenant"

    assert_text "Happy Tails & Co was added as pending."
    assert_text "happy-tails-co.localhost"
    assert_text "store_happy_tails_co"

    accept_confirm { click_on "Set up store" }
    assert_text "Setting up the store"

    # What ProvisionTenantJob does once the store app has set it up
    Tenant.find_by!(slug: "happy-tails-co").finish_provisioning!
    visit current_path
    assert_text "The store is live for customers."

    choose "Suspend"
    fill_in "Reason", with: "Unpaid invoice"
    accept_confirm { click_on "Change status" }
    assert_text "is now suspended"
    assert_text "Reason: Unpaid invoice"

    within("#activity") { assert_text "Changed tenant status · Happy Tails & Co · Active → Suspended" }
    click_on "Activity"
    assert_text "Added tenant · Happy Tails & Co"
    assert_text "Added domain · happy-tails-co.localhost"
  end
end
