module Tenants
  # "Set up store" on a pending tenant's page.
  class ProvisioningsController < ApplicationController
    def create
      tenant = Tenant.find_by!(slug: params[:tenant_id])

      if tenant.start_provisioning!(by: Current.user)
        ProvisionTenantJob.perform_later(tenant)
        redirect_to tenant, notice: "Setting up #{tenant.name}'s store…"
      else
        redirect_to tenant, alert: "#{tenant.name} is #{tenant.status}, so it can't be set up again."
      end
    end
  end
end
