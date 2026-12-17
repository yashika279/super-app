class DashboardController < ApplicationController
  def show
    @status_counts = Tenant.group(:status).count
    @recent_tenants = Tenant.includes(:primary_domain).order(created_at: :desc).limit(5)
  end
end
