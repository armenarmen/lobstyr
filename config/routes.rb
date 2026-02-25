Rails.application.routes.draw do
  # Health check
  get "up" => "rails/health#show", as: :rails_health_check

  # Auth
  get "login", to: "sessions#new"
  post "login", to: "sessions#create"
  delete "logout", to: "sessions#destroy"

  # Core
  resources :conversations, only: [ :index, :show, :create ]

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

  # Webhooks
  namespace :webhooks do
    post "telegram/:token", to: "telegram#create"
  end

  root "conversations#index"
end
