class Current < ActiveSupport::CurrentAttributes
  attribute :session
  # Request details for the activity log (see AuditEvent.record!)
  attribute :ip_address, :user_agent, :request_id
  # Who to name in the log when nobody is signed in, e.g. "Terminal" for rake tasks
  attribute :actor_name

  delegate :user, to: :session, allow_nil: true
end
