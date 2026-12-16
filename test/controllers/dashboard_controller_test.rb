require "test_helper"

class DashboardControllerTest < ActionDispatch::IntegrationTest
  test "renders the dashboard inside the console layout" do
    get root_path

    assert_response :success
    assert_select "title", "Dashboard | Platform Console"
    assert_select "#sidebar .nav-link.active[aria-current=page]", text: "Dashboard"
    assert_select "h1", "Dashboard"
  end
end
