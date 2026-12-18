class ApplicationController < ActionController::Base
  include Authentication
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  prepend_before_action :set_request_details

  private
    # For the activity log (AuditEvent.record!)
    def set_request_details
      Current.ip_address = request.remote_ip
      Current.user_agent = request.user_agent
      Current.request_id = request.request_id
    end
end
