class ChannelsController < ApplicationController
  before_action :set_channel, only: [ :edit, :update, :destroy ]

  def index
    @channels = current_agent.channels.order(:platform)
  end

  def new
    @channel = current_agent.channels.new(platform: params[:platform] || "telegram", status: "active")
  end

  def create
    @channel = current_agent.channels.new(channel_params)
    @channel.config = build_config_from_params

    if @channel.save
      redirect_to channels_path, notice: "#{@channel.platform.titleize} channel created"
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    @channel.assign_attributes(channel_params)
    @channel.config = build_config_from_params

    if @channel.save
      redirect_to channels_path, notice: "Channel updated"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @channel.destroy
    redirect_to channels_path, notice: "Channel deleted"
  end

  private

  def set_channel
    @channel = current_agent.channels.find(params[:id])
  end

  def channel_params
    params.require(:channel).permit(:platform, :status)
  end

  def build_config_from_params
    config_params = params.require(:channel).permit(config: {})[:config] || {}
    config_params.to_h.reject { |_, v| v.blank? }
  end
end
