Rails.application.routes.draw do
  devise_for :users, only: :sessions
  # Sign-up only. Account changes stay in UsersController, which checks ownership.
  devise_scope :user do
    get "users/sign_up", to: "users/registrations#new", as: :new_user_registration
    post "users", to: "users/registrations#create", as: :user_registration
  end

  get "dashboard", to: "dashboard#show", as: :dashboard

  resource :school_verification, only: %i[ new create ] do
    get :confirm, action: :confirmation
    post :confirm, as: :submit_confirmation
  end

  concern :community_membership_actions do
    post :join, to: "community_memberships#create"
    resource :membership, only: :destroy, controller: "community_memberships"
  end

  scope "/api/v1", as: :api_v1, defaults: { format: :json } do
    resource :notification_preference, only: %i[ edit update ], path: "me/notification_preference"
    resources :notifications, only: %i[ index show update ], path: "me/notifications"
    post "school_verification/request_link", to: "school_verifications#create", as: :school_verification_request_link
    post "school_verification/confirm", to: "school_verifications#confirm", as: :school_verification_confirm
    get "me/communities", to: "communities#joined", as: :my_communities
    resources :communities, only: %i[ index show ], concerns: :community_membership_actions
    resources :events, only: %i[ index show ]
    put "events/:event_id/rsvp", to: "event_attendances#update", as: :event_rsvp
    patch "events/:event_id/guests/:id", to: "event_attendances#approve", as: :event_guest
  end

  resources :event_posts
  resource :notification_preference, only: %i[ edit update ], path: :notification_preferences
  resources :notifications, only: %i[ index show update ]
  post "webhooks/twilio/status", to: "twilio_statuses#create", as: :twilio_status
  post "webhooks/stripe", to: "stripe_webhooks#create", as: :stripe_webhook
  resources :event_rsvps
  resources :events, except: :destroy do
    resources :event_posts, only: :create
    resource :saved_event, only: :create
    resource :attendance, only: :update, controller: "event_attendances"
    resources :check_ins, only: %i[ index create ], controller: "event_check_ins"
    resource :text_blast, only: :create
    patch :cancel, on: :member
    resource :buddy_matching, only: %i[ create destroy ]
    resources :buddies, only: :index
    resources :buddy_requests, only: %i[ create update ]
  end
  resources :saved_events, only: %i[ index destroy ]
  resource :subscription, only: %i[ show destroy ] do
    get :checkout
    post :checkout, action: :create_checkout
    get :cancel
    patch :resume
  end
  get "me/communities", to: "communities#joined", as: :my_communities
  resources :communities, only: %i[ index show ], concerns: :community_membership_actions
  resources :users, except: %i[ new create ]
  # Students only ever edit their own interests, so there's no user id in the URL.
  get "profile/interests", to: "interests#edit", as: :edit_interests
  patch "profile/interests", to: "interests#update", as: :interests
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  root "events#index"
end
