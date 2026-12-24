# Sample data for local development: `bin/rails db:seed` (safe to run again).
#
# Creates tenants in every status, with domains and integrations using fake
# test keys, plus an API client for the store app. Staff accounts are not
# seeded; create yours with `bin/rails staff:create`.
abort "Seeds contain fake keys and are for development only." if Rails.env.production?

Current.actor_name = "Seed data" # shown as the actor in the Activity log

def seed_tenant(name:, owner_name:, owner_email:, notes: nil, statuses: [], domains: [], integrations: {})
  slug = Tenant.slug_from(name)
  if (tenant = Tenant.find_by(slug: slug))
    puts "  exists  #{name} (#{tenant.status})"
    return tenant
  end

  tenant = Tenant.create!(name: name, owner_name: owner_name, owner_email: owner_email, notes: notes)
  domains.each { |hostname| tenant.domains.create!(hostname: hostname) }

  integrations.each do |provider, values|
    integration = tenant.integrations.build(provider: provider.to_s, enabled: values.fetch(:enabled, true),
                                            settings: values.fetch(:settings, {}))
    integration.assign_secrets(values.fetch(:secrets, {}), by: nil)
    integration.save!
  end

  # Seeded stores skip real provisioning; create their databases in the store
  # app with `bin/rails tenants:prepare`.
  statuses.each { |status, reason| tenant.change_status!(status, reason: reason, by: nil) }

  puts "  created #{name} (#{tenant.status})"
  tenant
end

puts "Tenants:"

seed_tenant(
  name: "Paws & Threads", owner_name: "Riya Mehta", owner_email: "riya@pawsandthreads.test",
  notes: "Pet food, clothing and accessories.",
  domains: %w[shop.pawsandthreads.test],
  statuses: [ "provisioning", "active" ],
  integrations: {
    razorpay: { settings: { key_id: "rzp_test_SeedPaws0001" },
                secrets: { key_secret: "seed-razorpay-secret-paws-0001", webhook_secret: "seed-webhook-paws" } },
    sendgrid: { settings: { from_email: "orders@pawsandthreads.test" },
                secrets: { api_key: "SG.seed-sendgrid-key-paws-0001" } },
    shiprocket: { settings: { api_user_email: "api@pawsandthreads.test" },
                  secrets: { api_user_password: "seed-shiprocket-pass-0001" } }
  }
)

seed_tenant(
  name: "Corner Books", owner_name: "Kabir Shah", owner_email: "kabir@cornerbooks.test",
  notes: "Independent bookshop; new and second-hand books.",
  statuses: [ "provisioning", "active" ],
  integrations: {
    stripe: { settings: { publishable_key: "pk_test_SeedBooks0001" },
              secrets: { secret_key: "sk_test_seed-stripe-secret-books-0001" } },
    twilio: { enabled: false, settings: { account_sid: "AC_seed_books_0001", from_number: "+15005550006" },
              secrets: { auth_token: "seed-twilio-token-books-0001" } }
  }
)

seed_tenant(
  name: "Green Leaf Organics", owner_name: "Meera Iyer", owner_email: "meera@greenleaf.test",
  notes: "Signed up last week; store not set up yet."
)

seed_tenant(
  name: "Urban Threads", owner_name: "Arjun Kapoor", owner_email: "arjun@urbanthreads.test",
  statuses: [ "provisioning", "active", [ "suspended", "Unpaid invoice for November" ] ],
  integrations: {
    razorpay: { settings: { key_id: "rzp_test_SeedUrban0001" }, secrets: { key_secret: "seed-razorpay-secret-urban-0001" } }
  }
)

seed_tenant(
  name: "Spice Route Foods", owner_name: "Fatima Khan", owner_email: "fatima@spiceroute.test",
  statuses: [ "provisioning", "active", [ "deactivated", "Client paused the business for the season" ] ]
)

seed_tenant(
  name: "Gadget Hub", owner_name: "Vikram Rao", owner_email: "vikram@gadgethub.test",
  statuses: [ "provisioning", "active", [ "deactivated", "Contract ended" ], [ "archived", "Closed for good; data export sent to client" ] ]
)

puts "\nAPI client:"
if (client = ApiClient.active.find_by(name: "Store app (development)"))
  puts "  exists  #{client.name} (#{client.masked_token}); revoke it in the console and seed again for a new token"
else
  client = ApiClient.issue!(name: "Store app (development)", by: nil)
  AuditEvent.record!("api_client.created", subject: client.name, details: { "token" => client.masked_token })
  puts "  created #{client.name}"
  puts "  token:  #{client.token}"
  puts "  Save it now (e.g. PLATFORM_API_TOKEN in the store app's .env); it isn't shown again."
end
