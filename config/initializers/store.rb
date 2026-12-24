# The store app, which the platform asks to set up a tenant's store
# (POST /internal/tenants/:slug/provision; see StoreClient).
#
# In production set STORE_INTERNAL_URL (an address only the platform can
# reach is best) and STORE_PROVISIONING_TOKEN (the same long random value as
# in the store app). Development defaults match the store's development defaults.
Rails.application.config.x.store.url = ENV["STORE_INTERNAL_URL"].presence || "http://localhost:3000"
Rails.application.config.x.store.provisioning_token =
  ENV["STORE_PROVISIONING_TOKEN"].presence || (Rails.env.development? ? "dev-only-provisioning-token" : nil)
