class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[ new create ]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_session_path, alert: "Too many attempts. Try again in a few minutes." }

  layout "auth"

  def new
    redirect_to root_path if authenticated?
  end

  def create
    if user = User.authenticate_by(params.permit(:email_address, :password))
      start_pending_sign_in_for(user)
      redirect_to user.two_factor_enabled? ? new_two_factor_challenge_path : new_two_factor_setup_path
    else
      record_failed_sign_in(User.find_by(email_address: params[:email_address].to_s.strip.downcase), stage: "password")
      redirect_to new_session_path, alert: "Try another email address or password."
    end
  end

  def destroy
    terminate_session
    redirect_to new_session_path, status: :see_other, notice: "You have been signed out."
  end
end
