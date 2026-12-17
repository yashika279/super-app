# Read-only list of every tenant's integrations (sidebar "Integrations").
# Adding, editing and removing happens per tenant in Tenants::IntegrationsController.
class IntegrationsOverviewController < ApplicationController
  def index
    @provider = IntegrationProvider.find(params[:provider])
    integrations = Integration.includes(:tenant).joins(:tenant).order("tenants.name", :provider)
    integrations = integrations.where(provider: @provider.key) if @provider
    @integrations = integrations
    @provider_counts = Integration.group(:provider).count
  end
end
