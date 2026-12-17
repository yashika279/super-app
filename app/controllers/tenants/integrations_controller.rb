module Tenants
  # Add, edit and remove one tenant's integrations (the read-only list of all
  # tenants' integrations is IntegrationsOverviewController). Secret fields are
  # write-only: the forms never contain saved values, and blank means "keep".
  class IntegrationsController < ApplicationController
    before_action :set_tenant
    before_action :set_integration, only: %i[ edit update destroy ]

    def new
      provider = IntegrationProvider.find(params[:provider])
      return redirect_to(tenant_path(@tenant, anchor: "integrations"), alert: "Choose a provider to add.") unless provider

      existing = @tenant.integrations.find_by(provider: provider.key)
      return redirect_to(edit_tenant_integration_path(@tenant, existing)) if existing

      @integration = @tenant.integrations.build(provider: provider.key)
    end

    def create
      @integration = @tenant.integrations.build(provider: params.dig(:integration, :provider))
      apply_form

      if @integration.save
        redirect_to tenant_path(@tenant, anchor: "integrations"), notice: "#{@integration.provider_info.name} was added."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      apply_form

      if @integration.save
        redirect_to tenant_path(@tenant, anchor: "integrations"), notice: "#{@integration.provider_info.name} was saved."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      @integration.destroy!
      redirect_to tenant_path(@tenant, anchor: "integrations"), status: :see_other,
                  notice: "#{@integration.provider_info.name} was removed and its keys deleted."
    end

    private
      def set_tenant
        @tenant = Tenant.find_by!(slug: params[:tenant_id])
      end

      def set_integration
        @integration = @tenant.integrations.find_by!(provider: params[:provider])
      end

      def apply_form
        provider = @integration.provider_info
        return unless provider

        form = params.fetch(:integration, {})
        @integration.enabled = form[:enabled] != "0" if form.key?(:enabled)
        @integration.settings = form.fetch(:settings, {}).permit(*provider.setting_fields.map(&:key)).to_h
        @integration.assign_secrets(form.fetch(:credentials, {}).permit(*provider.secret_fields.map(&:key)).to_h, by: Current.user)
      end
  end
end
