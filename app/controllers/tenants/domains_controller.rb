module Tenants
  class DomainsController < ApplicationController
    before_action :set_tenant
    before_action :set_domain, only: %i[ destroy make_primary ]

    def create
      domain = @tenant.domains.build(hostname: params.dig(:tenant_domain, :hostname).to_s)

      if domain.save
        redirect_to @tenant, notice: "#{domain.hostname} was added."
      else
        redirect_to @tenant, alert: "Domain #{domain.errors.full_messages_for(:hostname).to_sentence.downcase.presence || "couldn't be added"}."
      end
    end

    def destroy
      if @domain.destroy
        redirect_to @tenant, notice: "#{@domain.hostname} was removed.", status: :see_other
      else
        redirect_to @tenant, alert: @domain.errors.full_messages.to_sentence, status: :see_other
      end
    end

    def make_primary
      @domain.make_primary!
      redirect_to @tenant, notice: "#{@domain.hostname} is now the primary domain."
    end

    private
      def set_tenant
        @tenant = Tenant.find_by!(slug: params[:tenant_id])
      end

      def set_domain
        @domain = @tenant.domains.find(params[:id])
      end
  end
end
