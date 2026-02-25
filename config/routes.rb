Rails.application.routes.draw do
  # Health check
  get "up" => "rails/health#show", as: :rails_health_check

  # Auth
  get "login", to: "sessions#new"
  post "login", to: "sessions#create"
  delete "logout", to: "sessions#destroy"

  # Core
  resources :conversations, only: [ :index, :show, :create, :update, :destroy ]

  # Dashboard
  get "dashboard", to: "dashboard#show"

  # Agent settings
  resources :agents, only: [ :edit, :update ]

  # Skills
  resources :skills

  # Memories
  resources :memories, only: [ :index, :edit, :update, :destroy ]

  # Tool approvals
  resources :tool_approvals, only: [ :index, :create, :destroy ]

  # Channels
  resources :channels

  # Webhooks
  namespace :webhooks do
    post "telegram/:token", to: "telegram#create", as: :telegram
    post "slack", to: "slack#create"
    post "discord", to: "discord#create"
  end

  # Tool approval API (for in-chat approve/deny)
  post "tool_approvals/respond", to: "tool_approvals#respond_to_request", as: :tool_approval_respond

  root "conversations#index"
end
