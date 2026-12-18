# Two-step sign-in:
#   1. SessionsController checks the password and remembers the user as
#      "pending" in the (encrypted) Rails session for a few minutes.
#   2. TwoFactor controllers check a code (or set 2FA up the first time) and
#      only then create a Session record and its cookie.
module Authentication
  extend ActiveSupport::Concern

  PENDING_SIGN_IN_TTL = 5.minutes

  included do
    before_action :require_authentication
    helper_method :authenticated?
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
    end
  end

  private
    def authenticated?
      resume_session
    end

    def require_authentication
      resume_session || request_authentication
    end

    def resume_session
      Current.session ||= find_session_by_cookie
    end

    def find_session_by_cookie
      Session.active.find_by(id: cookies.signed[:session_id]) if cookies.signed[:session_id]
    end

    def request_authentication
      session[:return_to_after_authenticating] = request.url if request.get? || request.head?
      redirect_to new_session_path
    end

    def after_authentication_url
      session.delete(:return_to_after_authenticating) || root_url
    end

    # Step 1 passed: password was right, a code is still needed.
    def start_pending_sign_in_for(user)
      return_to = session[:return_to_after_authenticating]
      reset_session # new session id, so a pre-set one can't be reused (session fixation)
      session[:return_to_after_authenticating] = return_to if return_to
      session[:pending_sign_in] = { "user_id" => user.id, "expires_at" => PENDING_SIGN_IN_TTL.from_now.to_i }
    end

    def pending_sign_in_user
      pending = session[:pending_sign_in]
      return unless pending.is_a?(Hash) && pending["expires_at"].to_i > Time.current.to_i

      @pending_sign_in_user ||= User.find_by(id: pending["user_id"])
    end

    # Step 2 passed: create the real session. `method` is how the code was
    # checked, for the activity log.
    def complete_sign_in_for(user, method:)
      session.delete(:pending_sign_in)
      start_new_session_for(user).tap do
        AuditEvent.record!("auth.signed_in", user: user, details: { "method" => method })
      end
    end

    # A wrong password or code. `user` is nil when the email matches no account.
    def record_failed_sign_in(user, stage:)
      AuditEvent.record!("auth.sign_in_failed", user: user, actor_name: user ? nil : "Unknown email",
                                                details: { "stage" => stage })
    end

    def start_new_session_for(user)
      user.sessions.create!(user_agent: request.user_agent, ip_address: request.remote_ip).tap do |session|
        Current.session = session
        # Browser-session cookie (no "remember me"); the server also expires it after Session::LIFETIME
        cookies.signed[:session_id] = { value: session.id, httponly: true, same_site: :lax }
      end
    end

    def terminate_session
      AuditEvent.record!("auth.signed_out")
      Current.session.destroy
      cookies.delete(:session_id)
      reset_session
    end
end
