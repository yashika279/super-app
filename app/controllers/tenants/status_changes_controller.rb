module Tenants
  class StatusChangesController < ApplicationController
    def create
      @tenant = Tenant.find_by!(slug: params[:tenant_id])
      new_status = params[:status].to_s

      unless @tenant.manual_status_changes.include?(new_status)
        return redirect_to @tenant, alert: "#{@tenant.name} can't be changed from #{@tenant.status} to #{new_status.presence || "nothing"}."
      end

      @tenant.change_status!(new_status, reason: params[:reason], by: Current.user)
      redirect_to @tenant, notice: "#{@tenant.name} is now #{@tenant.status}."
    rescue ActiveRecord::RecordInvalid
      redirect_to @tenant, alert: @tenant.errors.full_messages.to_sentence
    end
  end
end
