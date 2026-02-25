class SessionsController < ApplicationController
  skip_before_action :authenticate!, only: [ :new, :create ]

  def new
  end

  def create
    password_digest = lobstyr_config.dig(:auth, :password_digest).to_s
    if password_digest.present? && BCrypt::Password.new(password_digest).is_password?(params[:password])
      session[:authenticated] = true
      session[:authenticated_at] = Time.current.to_i
      redirect_to root_path, notice: "Welcome back!"
    else
      flash.now[:alert] = "Invalid password"
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    reset_session
    redirect_to login_path, notice: "Logged out"
  end

  private

  def lobstyr_config
    Rails.application.config.lobstyr
  end
end
