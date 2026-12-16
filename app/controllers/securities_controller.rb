# The signed-in user's own sign-in security: 2FA status and recovery codes.
class SecuritiesController < ApplicationController
  def show
    @user = Current.user
  end
end
