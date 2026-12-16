# Second sign-in step. Only reachable for a few minutes after a correct
# password (see Authentication#start_pending_sign_in_for).
module TwoFactor
  class BaseController < ApplicationController
    allow_unauthenticated_access
    before_action :require_pending_sign_in

    # Per IP, and per account so an attacker who knows the password can't
    # spread code guesses over many IPs.
    rate_limit to: 10, within: 3.minutes, only: :create, name: "two-factor-ip",
               with: -> { too_many_attempts }
    rate_limit to: 5, within: 5.minutes, only: :create, name: "two-factor-user",
               by: -> { "user-#{pending_sign_in_user&.id}" }, with: -> { too_many_attempts }

    layout "auth"

    private
      def require_pending_sign_in
        @user = pending_sign_in_user
        return if @user

        session.delete(:pending_sign_in)
        redirect_to new_session_path, alert: "Please sign in again."
      end

      def too_many_attempts
        session.delete(:pending_sign_in)
        redirect_to new_session_path, alert: "Too many wrong codes. Wait a few minutes, then sign in again."
      end
  end
end
