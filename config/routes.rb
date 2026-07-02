Rails.application.routes.draw do
  root "home#index"

  get "/sign_up", to: "registrations#new"
  post "/sign_up", to: "registrations#create"

  get "/login", to: "sessions#new"
  post "/login", to: "sessions#create"
  delete "/logout", to: "sessions#destroy"

  resource :profile, only: [:show, :edit, :update]
  resources :documents, only: [:create, :destroy]
end
