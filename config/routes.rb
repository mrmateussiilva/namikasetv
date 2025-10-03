Rails.application.routes.draw do
  get "upload_chunks/create"
  get "upload_chunks/show"
  get "upload_chunks/progress"
  get "upload_chunks/complete"
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Rotas para o sistema de vídeos
  resources :videos do
    member do
      get :status
      patch :cancel_upload
    end
    
    # Rotas para upload em chunks
    resources :upload_chunks, only: [:index, :create, :show, :destroy] do
      collection do
        get :progress
        post :complete
        delete :destroy_all
      end
    end
  end

  # Defines the root path route ("/")
  root "videos#index"
end
