# Asks for a code from the authenticator app (or a recovery code).
module TwoFactor
  class ChallengesController < BaseController
    before_action -> { redirect_to new_two_factor_setup_path unless @user.two_factor_enabled? }

    def new
    end

    def create
      if @user.verify_otp(params[:code])
        complete_sign_in_for(@user, method: "authenticator app")
        redirect_to after_authentication_url
      elsif @user.consume_recovery_code(params[:code])
        complete_sign_in_for(@user, method: "recovery code")
        redirect_to after_authentication_url, notice: recovery_code_notice
      else
        record_failed_sign_in(@user, stage: "code")
        flash.now[:alert] = "That code didn't work. Enter the newest code from your authenticator app."
        render :new, status: :unprocessable_entity
      end
    end

    private
      def recovery_code_notice
        left = @user.recovery_codes.unused.count
        "Signed in with a recovery code. #{left} #{"code".pluralize(left)} left; you can make new ones on the Security page."
      end
  end
end
