require "test_helper"

class Api::V1::TenantsControllerTest < ActionDispatch::IntegrationTest
  AUTH = { "Authorization" => "Bearer plat_store-test-token" }.freeze

  def get_json(path, headers: AUTH)
    get path, headers: headers
    response.parsed_body
  end

  test "needs a valid, unrevoked token" do
    [ {}, { "Authorization" => "Bearer plat_wrong" }, { "Authorization" => "Bearer plat_revoked-token" },
      { "Authorization" => "Basic #{Base64.strict_encode64("a:b")}" } ].each do |headers|
      get api_v1_tenants_path, headers: headers
      assert_response :unauthorized
      assert_equal({ "error" => "Missing or invalid API token" }, response.parsed_body)
      assert_match(/Bearer/, response.headers["WWW-Authenticate"])
    end
  end

  test "a signed-in staff cookie is not enough" do
    sign_in_as users(:one)
    get api_v1_tenant_path(tenants(:paws).slug)
    assert_response :unauthorized
  end

  test "index lists every tenant's routing info without secrets" do
    body = get_json(api_v1_tenants_path)

    assert_response :success
    paws = body["tenants"].find { it["slug"] == "paws-threads" }
    assert_equal %w[active store_paws_threads], paws.values_at("status", "database_name")
    assert_equal [ { "hostname" => "paws-threads.localhost", "primary" => true },
                   { "hostname" => "shop.pawsandthreads.example", "primary" => false } ], paws["domains"]
    assert_equal body["tenants"].size, Tenant.count
    assert_not_includes response.body, "rzp-secret-value"
    assert_not_includes response.body, "integrations"
  end

  test "index can look a tenant up by hostname" do
    body = get_json(api_v1_tenants_path(hostname: "Shop.PawsAndThreads.example"))
    assert_equal [ "paws-threads" ], body["tenants"].pluck("slug")

    assert_empty get_json(api_v1_tenants_path(hostname: "unknown.example"))["tenants"]
  end

  test "show gives an active tenant's enabled integrations with their secrets" do
    body = get_json(api_v1_tenant_path("paws-threads"))

    assert_response :success
    assert_equal "Paws & Threads", body["name"]
    assert_equal({ "name" => "Riya Mehta", "email" => "riya@pawsandthreads.example" }, body["owner"])
    assert_equal [ "razorpay" ], body["integrations"].keys # sendgrid is switched off
    razorpay = body["integrations"]["razorpay"]
    assert_equal "rzp-secret-value-ABCD1234", razorpay.dig("secrets", "key_secret")
    assert_equal integrations(:paws_razorpay).settings, razorpay["settings"]
    assert_equal "private, no-store", response.headers["Cache-Control"]
  end

  test "a tenant that isn't active gets no integrations" do
    integration = tenants(:books).integrations.build(provider: "sendgrid", settings: { "from_email" => "a@b.example" })
    integration.assign_secrets({ "api_key" => "books-sendgrid-key" }, by: nil)
    integration.save!

    body = get_json(api_v1_tenant_path("corner-books"))
    assert_equal "suspended", body["status"]
    assert_equal({}, body["integrations"])
    assert_not_includes response.body, "books-sendgrid-key"
  end

  test "unknown tenant is a JSON 404" do
    get_json(api_v1_tenant_path("nope"))
    assert_response :not_found
    assert_equal({ "error" => "Not found" }, response.parsed_body)
  end

  test "unchanged config answers 304; any change gives a new version" do
    get_json(api_v1_tenant_path("paws-threads"))
    etag = response.headers["ETag"]
    version = response.parsed_body["version"]

    get api_v1_tenant_path("paws-threads"), headers: AUTH.merge("If-None-Match" => etag)
    assert_response :not_modified

    travel 1.second do
      integrations(:paws_razorpay).tap { it.assign_secrets({ "key_secret" => "rotated-secret-5678" }, by: nil) }.save!
    end
    get api_v1_tenant_path("paws-threads"), headers: AUTH.merge("If-None-Match" => etag)
    assert_response :success
    assert_not_equal version, response.parsed_body["version"]
    assert_equal "rotated-secret-5678", response.parsed_body.dig("integrations", "razorpay", "secrets", "key_secret")
  end

  test "domain changes and status changes also bump the version" do
    tenant = tenants(:paws)
    [ -> { tenant.domains.create!(hostname: "new.paws.example") },
      -> { tenant_domains(:paws_custom).destroy! },
      -> { tenant.change_status!("suspended", reason: "Unpaid", by: nil) } ].each_with_index do |change, i|
      before = TenantConfig.new(tenant.reload).version
      travel(i + 1) { change.call }
      assert_not_equal before, TenantConfig.new(tenant.reload).version
    end
  end

  test "records when the client was last used" do
    get_json(api_v1_tenants_path)
    assert_equal "127.0.0.1", api_clients(:store).reload.last_used_ip
  end
end
