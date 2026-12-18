# Shows freshly made recovery codes exactly once, and replaces them on request.
# New codes travel to #show in the flash (encrypted session cookie, cleared
# after this one page view), so they are never stored in plain text.
class RecoveryCodesController < ApplicationController
  rate_limit to: 5, within: 5.minutes, only: :create,
             by: -> { "user-#{Current.user&.id}" },
             with: -> { redirect_to security_path, alert: "Too many attempts. Try again in a few minutes." }

  def show
    @recovery_codes = flash[:recovery_codes]
    return redirect_to(security_path) if @recovery_codes.blank?

    response.headers["Cache-Control"] = "no-store"
  end

  # Needs a current code from the authenticator app, so a stolen session
  # alone can't replace the codes.
  def create
    if Current.user.verify_otp(params[:code])
      flash[:recovery_codes] = Current.user.regenerate_recovery_codes!
      AuditEvent.record!("auth.recovery_codes_regenerated")
      redirect_to recovery_codes_path
    else
      redirect_to security_path, alert: "That code didn't work, so your recovery codes were not changed."
    end
  end
end
