# The activity log (sidebar "Activity"). Read-only: events are written by the
# models and sign-in controllers, never edited.
class AuditEventsController < ApplicationController
  PER_PAGE = 50

  def index
    @category = params[:category].presence_in(AuditEvent::CATEGORIES.keys)
    @tenant = Tenant.find_by(slug: params[:tenant]) if params[:tenant].present?
    @user = User.find_by(id: params[:user]) if params[:user].present?

    events = AuditEvent.includes(:tenant).newest_first
    events = events.in_category(@category) if @category
    events = events.where(tenant: @tenant) if @tenant
    events = events.where(user: @user) if @user
    events = events.where(id: ...params[:before].to_i) if params[:before].present?

    # One extra row tells us whether there is an older page
    @events = events.limit(PER_PAGE + 1).to_a
    @older = @events.pop if @events.size > PER_PAGE
  end
end
