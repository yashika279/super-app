require "application_system_test_case"

class IntegrationsTest < ApplicationSystemTestCase
  setup { sign_in_as users(:one) }

  test "add Stripe to a tenant; its secret is never shown again" do
    visit tenant_path(tenants(:books))
    click_on "Add integration"
    click_on "Stripe"

    fill_in "Publishable key", with: "pk_test_books123"
    fill_in "Secret key", with: "sk_test_books-secret-QWER5678"
    click_on "Add Stripe"

    assert_text "Stripe was added."
    within "#integrations" do
      assert_text "•••• 5678"
      assert_text "Test keys"
      assert_no_text "sk_test_books-secret-QWER5678"
      click_on "Stripe"
    end

    assert_field "Secret key", with: ""
    assert_selector "input[placeholder*='•••• 5678']"
  end
end
