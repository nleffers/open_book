Rails.application.routes.draw do
  root "home#show"

  resource :registration, only: %i[ new create ]
  resource :session
  resources :passwords, param: :token

  # Such as /projects/1/drafts/2/chapters/3: a draft goes by its number, and a chapter by its position.
  resources :projects, only: %i[ new create show edit update ] do
    resources :readerships, only: :destroy
    resources :invitations, only: %i[ create destroy ]
    resources :uploads, only: %i[ new create show update ]
    resources :drafts, only: %i[ show update ], param: :number do
      resource :notes, only: %i[ edit update ]
      resources :chapters, only: :show, param: :position do
        resources :comments, only: :create do
          resource :vote, only: %i[ update destroy ]
        end
      end
    end
  end

  # The link in an invite's email, such as /invitations/abc123.
  resources :invitations, only: :show, param: :token do
    post :accept, on: :member
  end

  resources :series, only: %i[ new create show edit update ] do
    patch :move, on: :member
  end

  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
end
