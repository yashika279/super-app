# Staff create and revoke tokens for apps that read tenant config. A new token
# is shown once, carried to #index in the flash (like recovery codes).
class ApiClientsController < ApplicationController
  def index
    @api_clients = ApiClient.includes(:created_by, :revoked_by).ordered
    @new_token = flash[:api_token]
    response.headers["Cache-Control"] = "no-store" if @new_token
  end

  def new
    @api_client = ApiClient.new
  end

  def create
    client = ApiClient.issue!(name: params.dig(:api_client, :name).to_s.strip, by: Current.user)
    AuditEvent.record!("api_client.created", subject: client.name, details: { "token" => client.masked_token })
    flash[:api_token] = { "name" => client.name, "token" => client.token }
    redirect_to api_clients_path
  rescue ActiveRecord::RecordInvalid => e
    @api_client = e.record
    render :new, status: :unprocessable_entity
  end

  def destroy
    client = ApiClient.find(params[:id])
    unless client.revoked?
      client.revoke!(by: Current.user)
      AuditEvent.record!("api_client.revoked", subject: client.name, details: { "token" => client.masked_token })
    end
    redirect_to api_clients_path, status: :see_other, notice: "#{client.name} was revoked; its token no longer works."
  end
end
