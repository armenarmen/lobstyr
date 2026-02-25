class ApplicationController < ActionController::Base
  allow_browser versions: :modern
  stale_when_importmap_changes

  before_action :authenticate!

  helper_method :current_agent

  private

  def authenticate!
    return if session[:authenticated]

    redirect_to login_path
  end

  def current_agent
    @current_agent ||= Agent.default
  end
end
