Rails.application.routes.draw do
  root "home#show"

  resource :registration, only: %i[ new create ]
  resource :session, only: %i[ new create destroy ]
  # For support and moderator accounts, after their password: a code from an authenticator app, and setting up the app.
  resource :second_step, only: %i[ new create ]
  resource :authenticator, only: %i[ new create ]
  # "Try the demo" on the sign-in page (#31).
  resource :demo_session, only: :create
  # The signed-in user's own page. There are no pages about other users.
  resource :profile, only: %i[ show edit update destroy ]
  # Another device they're signed in on, such as /other_sessions/1.
  resources :other_sessions, only: :destroy
  # What Open Book keeps, and who can see it.
  resource :privacy_policy, only: :show, path: "privacy"
  # The link sent to someone who's signed up, such as /registration_confirmations/abc123.
  resources :registration_confirmations, only: %i[ show update ], param: :token
  # The link sent to a new email address, such as /email_confirmations/abc123.
  resources :email_confirmations, only: %i[ show update ], param: :token
  resources :passwords, only: %i[ new create edit update ], param: :token

  # Such as /projects/1/drafts/2/chapters/3: a draft goes by its number, and a chapter by its position.
  resources :projects, only: %i[ new create show edit update destroy ] do
    resources :readerships, only: %i[ update destroy ] do
      # The writer banning someone, by the pseudonym they had.
      resources :bans, only: %i[ new create ]
    end
    resources :bans, only: :show do
      # The writer lifting it, or turning down an appeal.
      resource :lift, only: :create
      resource :refusal, only: :create
    end
    resources :invitations, only: %i[ create destroy ]
    resources :uploads, only: %i[ new create show ] do
      # The writer choosing what to import from a Scrivener project.
      resource :choice, only: :create, controller: "upload_choices"
    end
    resources :drafts, only: %i[ new create show edit update ], param: :number do
      # The writer choosing which chapters readers can see.
      resource :viewable_chapters, only: :update
      # The writer telling readers about chapters they can now see.
      resources :notifications, only: :create, controller: "draft_notifications"
      # Every comment readers have made on it, for the writer.
      resources :comments, only: :index, controller: "draft_comments"
      resources :chapters, only: :show, param: :position do
        resources :comments, only: %i[ create update destroy ] do
          resource :vote, only: %i[ update destroy ]
          # Reporting it to the moderators.
          resource :report, only: %i[ new create ]
        end
        # The writer opening a highlight, which marks its comments read.
        resource :read_comments, only: :update
        # The writer putting this chapter on Open Mic, or taking it off.
        resource :posting, only: %i[ new create edit update destroy ]
      end
    end
  end

  # The link in an invite's email, such as /invitations/abc123.
  resources :invitations, only: :show, param: :token, controller: "invitation_links" do
    resource :acceptance, only: :create
  end

  # Open Mic: chapters shared with everyone signed in, such as /open_mic/1, and comments and votes on them, and
  # reporting a comment.
  resources :postings, path: "open_mic", only: %i[ index show ] do
    resources :comments, only: %i[ create update destroy ] do
      resource :vote, only: %i[ update destroy ]
      resource :report, only: %i[ new create ]
    end
  end

  # Reporting a problem to support, signed in or not.
  resources :tickets, only: %i[ new create ]

  # A user answering support's request to see their account.
  resources :access_requests, only: [] do
    resource :approval, only: :create
    resource :dismissal, only: :create
  end

  # For support accounts only (#29), such as /support/users/2/projects/3.
  namespace :support do
    root "tickets#index"
    resources :tickets, only: %i[ index show ] do
      resource :closure, only: :create
    end
    resources :users, only: %i[ index show ] do
      resource :password_reset, only: :create
      resources :access_requests, only: :create
      # Only while the user allows it.
      resources :projects, only: :show do
        resources :drafts, only: :show, param: :number do
          resources :chapters, only: :show, param: :position
        end
      end
    end
  end

  # For moderator accounts only (#73), such as /moderation/reported_comments/1.
  namespace :moderation do
    root "reported_comments#index"
    resources :reported_comments, only: %i[ index show ] do
      resource :closure, only: :create
      resource :comment, only: :destroy
      # Finding out who the commenter is.
      resources :identity_checks, only: :create
      resources :bans, only: %i[ new create ]
      # From the whole app.
      resource :app_ban, only: %i[ new create ]
    end
    resources :bans, only: %i[ index show ] do
      resource :lift, only: :create
      resource :refusal, only: :create
    end
  end

  # A user's notifications, from the bell in the header.
  resources :notifications, only: %i[ index show ]
  # The link in a notification email that turns them off, such as /unsubscribes/abc123.
  resources :unsubscribes, only: %i[ show update ], param: :token
  # The link in an email about a ban, to see it and appeal it, such as /appeals/abc123.
  resources :appeals, only: %i[ show update ], param: :token

  resources :series, only: %i[ new create show edit update destroy ] do
    # Moving one of its books up or down a place.
    resource :position, only: :update
  end

  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Whether the app can reach its database, which /up doesn't check.
  resource :database_check, only: :show, path: "up/database"

  # The errors that were saved. Without a password it would be open to anyone, so then it isn't here at all.
  mount SolidErrors::Engine, at: "/solid_errors" if SolidErrors.password.present?

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
end
