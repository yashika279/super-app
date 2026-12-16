require "application_system_test_case"

class NavigationTest < ApplicationSystemTestCase
  # The browser is shared between tests, so each test sets its own window size.
  test "sidebar is always visible on desktop" do
    page.driver.browser.manage.window.resize_to(1400, 900)
    visit root_path

    assert_selector ".app-sidebar .sidebar-brand", text: "Platform Console"
    assert_selector "#sidebar .nav-link.active", text: "Dashboard"
    assert_no_selector "button[aria-controls=sidebar]"
  end

  # Also proves Bootstrap's JavaScript loads (the offcanvas needs it).
  test "menu button opens the sidebar drawer on small screens" do
    page.driver.browser.manage.window.resize_to(600, 800)
    visit root_path

    assert_no_selector "#sidebar.show"
    find("button[aria-controls=sidebar]").click
    assert_selector "#sidebar.show .nav-link.active", text: "Dashboard"
  end
end
