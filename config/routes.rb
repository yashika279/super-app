Rails.application.routes.draw do
  # Sign-in: password first, then a two-factor code (or first-time 2FA setup)
  resource :session, only: %i[ new create destroy ]
  namespace :two_factor do
    resource :challenge, only: %i[ new create ]
    resource :setup, only: %i[ new create ]
  end

  # Client stores; never deleted, only archived
  resources :tenants, except: :destroy do
    scope module: :tenants do
      resources :status_changes, only: :create
      resource :provisioning, only: :create # "Set up store"
      resources :domains, only: %i[ create destroy ] do
        patch :make_primary, on: :member
      end
      resources :integrations, only: %i[ new create edit update destroy ], param: :provider
    end
  end

  # Read-only list of every tenant's integrations
  get "integrations", to: "integrations_overview#index", as: :integrations

  # Activity log (append-only)
  resources :audit_events, only: :index, path: "activity"

  # Tokens for apps that read tenant config (the store app)
  resources :api_clients, only: %i[ index new create destroy ]

  # Config API for the store app; bearer-token auth (Api::BaseController)
  namespace :api do
    namespace :v1 do
      resources :tenants, only: %i[ index show ], param: :slug
    end
  end

  # The signed-in user's own sign-in security
  resource :security, only: :show
  resource :recovery_codes, only: %i[ show create ]

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  root "dashboard#show"
end
