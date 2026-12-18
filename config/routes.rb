Rails.application.routes.draw do
  root "home#index"
  resource :session
  resources :passwords, param: :token
  resources :cats, only: [ :index, :show, :new, :create ] do
    # 世話の記録は猫ごとに追加する（POST /cats/:cat_id/care_logs）
    resources :care_logs, only: [ :create ]
  end
  resources :sightings, only: [ :index, :new, :create, :edit, :update ] do
    get :complete, on: :collection
  end
  # 世話人用：自分の地区に届いた報告の一覧と、猫の紐づけ・対応状況の更新
  resources :area_sightings, only: [ :index, :update ]
  # 市の職員用：地区ごとの猫の数・耳先カット率・被害報告件数の集計
  resources :area_summaries, only: [ :index ]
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
