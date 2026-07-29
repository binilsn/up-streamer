class ProfilesController < ApplicationController
  def show
    @user = current_user
    @webhook_endpoints = WebhookEndpoint.includes(:service).order(created_at: :desc)
  end

  def update
    @user = current_user
    if @user.update_with_password(user_params)
      bypass_sign_in(@user)
      redirect_to profile_path, notice: "Profile updated successfully."
    else
      @webhook_endpoints = WebhookEndpoint.includes(:service).order(created_at: :desc)
      render :show, status: :unprocessable_entity
    end
  end

  private

  def user_params
    params.require(:user).permit(:email, :current_password, :password, :password_confirmation)
  end
end
