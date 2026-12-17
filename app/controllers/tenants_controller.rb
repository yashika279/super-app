class TenantsController < ApplicationController
  before_action :set_tenant, only: %i[ show edit update ]

  def index
    @status_counts = Tenant.group(:status).count
    @status = params[:status].presence_in(Tenant::STATUSES)
    @query = params[:q].to_s.strip

    tenants = Tenant.includes(:primary_domain).order(:name)
    tenants = tenants.where(status: @status) if @status
    tenants = tenants.search(@query) if @query.present?
    @tenants = tenants
  end

  def show
  end

  def new
    @tenant = Tenant.new
  end

  def create
    @tenant = Tenant.new(tenant_params.merge(slug: params.dig(:tenant, :slug)))

    if @tenant.save
      redirect_to @tenant, notice: "#{@tenant.name} was added as pending."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @tenant.update(tenant_params)
      redirect_to @tenant, notice: "Details saved."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private
    def set_tenant
      @tenant = Tenant.find_by!(slug: params[:id])
    end

    # slug is only accepted on create (see #create); status has its own controller
    def tenant_params
      params.expect(tenant: %i[ name owner_name owner_email notes ])
    end
end
