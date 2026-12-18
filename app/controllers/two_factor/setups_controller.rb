# First sign-in: 2FA is required, so the user links an authenticator app
# before they get a session.
module TwoFactor
  class SetupsController < BaseController
    before_action -> { redirect_to new_two_factor_challenge_path if @user.two_factor_enabled? }
    before_action :prepare_qr_code

    def new
    end

    def create
      if (codes = @user.enable_two_factor!(params[:code]))
        AuditEvent.record!("auth.two_factor_enabled", user: @user)
        complete_sign_in_for(@user, method: "two-factor setup")
        flash[:recovery_codes] = codes
        redirect_to recovery_codes_path
      else
        record_failed_sign_in(@user, stage: "two-factor setup code")
        flash.now[:alert] = "That code didn't work. Check that you scanned the code below, then enter the newest code."
        render :new, status: :unprocessable_entity
      end
    end

    private
      def prepare_qr_code
        @user.prepare_two_factor!
        @qr_code_svg = RQRCode::QRCode.new(@user.otp_provisioning_uri)
                                      .as_svg(module_size: 4, use_path: true, viewbox: true, svg_attributes: { class: "qr-code", role: "img", "aria-label": "QR code for your authenticator app" })
      end
  end
end
