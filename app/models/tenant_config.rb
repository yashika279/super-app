# What the store app gets from GET /api/v1/tenants/:slug.
#
# Integrations (with their secrets) are included only while the tenant is
# active and only for integrations that are switched on: a closed store has no
# reason to hold payment keys.
class TenantConfig
  attr_reader :tenant

  def initialize(tenant)
    @tenant = tenant
  end

  # Changes whenever anything in the config changes (domains and integrations
  # touch the tenant), so the store can send If-None-Match and get a 304.
  def version
    tenant.updated_at.utc.iso8601(6)
  end

  def as_json(*)
    summary.merge(
      owner: { name: tenant.owner_name, email: tenant.owner_email },
      integrations: integrations
    )
  end

  # Index entry: enough to route a request by hostname. No secrets.
  def summary
    {
      slug: tenant.slug,
      name: tenant.name,
      status: tenant.status,
      database_name: tenant.database_name,
      domains: tenant.domains.map { { hostname: it.hostname, primary: it.primary? } },
      version: version
    }
  end

  private
    def integrations
      return {} unless tenant.active?

      tenant.integrations.select(&:enabled?).to_h { [ it.provider, it.store_config ] }
    end
end
