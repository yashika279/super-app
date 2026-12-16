require "test_helper"

class DashboardControllerTest < ActionDispatch::IntegrationTest
  test "requires sign-in" do
    get root_path
    assert_redirected_to new_session_path
  end

  test "renders the dashboard inside the console layout" do
    sign_in_as(users(:one))

    get root_path

    assert_response :success
    assert_select "title", "Dashboard | Platform Console"
    assert_select "#sidebar .nav-link.active[aria-current=page]", text: "Dashboard"
    assert_select "h1", "Dashboard"
    assert_select ".app-topbar", /Asha Rao/
  end
end
