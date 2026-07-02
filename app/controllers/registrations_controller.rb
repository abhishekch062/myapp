class RegistrationsController < ApplicationController
  def new
    redirect_to profile_path if logged_in?
    @user = User.new
  end

  def create
    @user = User.new(user_params)

    if @user.save
      session[:user_id] = @user.id
      redirect_to profile_path, notice: "Your account has been created."
    else
      flash.now[:alert] = "Please fix the errors below."
      render :new
    end
  end

  private

  def user_params
    params.require(:user).permit(
      :full_name,
      :email,
      :phone,
      :address,
      :city,
      :state,
      :country,
      :postal_code,
      :bio,
      :password,
      :password_confirmation
    )
  end
end
