module Api
  module V1
    # GET /api/v1/tenants            every tenant's routing info (no secrets)
    # GET /api/v1/tenants?hostname=... the same, for the tenant serving that hostname
    # GET /api/v1/tenants/:slug      one tenant's full config, with integration secrets
    class TenantsController < BaseController
      def index
        tenants = Tenant.includes(:domains).order(:slug)
        if params[:hostname].present?
          hostname = TenantDomain.normalize_value_for(:hostname, params[:hostname].to_s)
          tenants = tenants.where(id: TenantDomain.where(hostname: hostname).select(:tenant_id))
        end

        render json: { tenants: tenants.map { TenantConfig.new(it).summary } }
      end

      def show
        tenant = Tenant.includes(:domains, :integrations).find_by!(slug: params[:slug])
        config = TenantConfig.new(tenant)

        render json: config if stale?(etag: config.version, last_modified: tenant.updated_at)
      end
    end
  end
end
