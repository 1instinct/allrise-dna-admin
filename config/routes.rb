Rails.application.routes.draw do
  # This line mounts Spree's routes at the root of your application.
  mount Spree::Core::Engine, at: '/'

  resources :apidocs, only: [:index] do
    collection do
      get 'swagger_ui'
    end
  end
end

Spree::Core::Engine.add_routes do
  # In-app purchases (App Store / Google Play): app API, store notifications, admin.
  namespace :api, defaults: { format: 'json' } do
    namespace :v1 do
      namespace :iap do
        resources :transactions, only: %i[index show create]
        resources :entitlements, only: :index
        resources :products, only: :index
        post :restore, to: 'restores#create'
        get :account_token, to: 'account_tokens#show'
        post 'apple/notifications', to: 'apple_notifications#create', as: :apple_notifications
        post 'google/notifications', to: 'google_notifications#create', as: :google_notifications
      end
    end
  end

  namespace :admin, path: Spree.admin_path do
    resources :iap_transactions, only: %i[index show] do
      member { post :revoke }
    end
    resources :iap_products, except: :show
    resources :entitlements, only: [] do
      member { post :revoke }
    end
  end

  namespace :admin, path: Spree.admin_path do
    resource :theme, only: [:show, :update], controller: 'theme'

    resources :messages do
      collection do
        get :conversation
        get :conversations
      end
      collection do
        get :conversation
        get :conversations
      end
      resources :message_support, only: [:index]
    end 

    get "/messages/support" => "messages#message_support"
    get "/menu_items/show_menu_item" => "menu_items#show_menu_item"
    get "/menu_locations/show_menu_location" => "menu_locations#show_menu_location"

    resources :live_stream do
      collection do
        get :generate_playback
      end
    end
    
    resources :homepage_sections do
      member do
        post :move_up
        post :move_down
        patch :toggle_visibility
      end
    end

    resources :content_assets, except: [:show]

    resources :contacts
    resources :app_settings, only: [:index, :create, :destroy]

    resources :products, only: [] do
      resources :product_videos, except: :show do
        collection do
          post :update_positions
        end
      end
    end

    resources :threads do
      member do
        get :conversation
      end
    end

    resources :push_notifications, only: [:index] do
      collection do
        post :send_notification
        post :notify_product
      end
    end

    resources :menu_locations do
      resources :menu_items
    end
    resources :menu_items, except: :show do
      member do
        get :children
      end
    end

    # Profile moderation.
    resources :content_reports, only: [:index, :show] do
      member do
        post :dismiss
        post :hide_profile
        post :remove_photo
        post :clear_bio
        post :lock_account
        post :hide_review
        post :restore_review
      end
    end
    resources :user_profiles, only: [] do
      member do
        post :hide
        post :unhide
      end
    end
    resources :users, only: [] do
      resource :account_lock, only: [:create, :destroy]
    end
  end
  namespace :admin do
    resources :menu_items, except: :show do
      member do
        get :children
      end
    end
  end

  namespace :api, constraints: { format: 'json' } do
    namespace :v1 do
      resources :live_stream do
        member do
          post :add_watcher
          post :remove_watcher
        end
      end
      resources :homepage_sections
      resources :content_assets, only: [:index, :show, :create, :update, :destroy]
      resources :favorites, only: [:index, :destroy] do
        collection do
          post :toggle
          get :check
        end
        member do
          post :toggle_public
        end
      end
      resources :users do
        collection do
          post :sign_up
          post :sign_in
        end
        member do
          get :profile
          post :follow
          post :unfollow
        end
      end
      resources :pages, only: [:index, :show], controller: 'pages', param: :slug
      # The signed-in user deletes their own account (OAuth bearer required).
      resource :account, only: [:destroy], controller: 'account', defaults: { format: 'json' }
      # Public profiles, follows, blocks and reports.
      defaults format: 'json' do
        resource :profile, only: [:show, :update], controller: 'profile' do
          put :avatar, action: :update_avatar
          delete :avatar, action: :destroy_avatar
        end
        resources :profiles, only: [:show], param: :handle do
          collection do
            get :handle_available
          end
          member do
            post :follow
            delete :follow, action: :unfollow
          end
        end
        resources :blocks, only: [:index, :create, :destroy], param: :handle
        resources :reports, only: [:create]
      end
      resources :contacts
      resources :messages
      resources :push_subscriptions, only: [:create, :destroy]
      resources :app_settings, only: [] do
        collection do
          get :latest
        end
      end
      resources :threads
      resources :menu_items, only: [:index, :show] do
        member do
          get :children
        end
      end
      resources :menu_locations, only: [:index, :show] do
        member do
          get :menu_items
        end
      end
    end

    namespace :v2 do
      namespace :storefront do
        resource :store, only: [:show], path: 'default_store', as: :default_store, controller: 'store'
      end
    end
  end
end

# App feedback: the app's endpoint and the admin's Feedback tab.
Spree::Core::Engine.add_routes do
  namespace :api, defaults: { format: 'json' } do
    namespace :v1 do
      post :feedback, to: 'feedback#create', as: :feedback
    end
  end

  namespace :admin, path: Spree.admin_path do
    resources :app_feedbacks, path: 'feedback', only: %i[index show update] do
      collection { post :bulk_archive }
    end
  end
end

# Digital library (ownership, signed download links, free claims) and direct uploads.
Spree::Core::Engine.add_routes do
  namespace :api, defaults: { format: 'json' } do
    namespace :v1 do
      get 'library', to: 'library#index', as: :library
      post 'library/claim', to: 'library#claim', as: :library_claim
      post 'library/:ownership_id/links', to: 'library#links', as: :library_links
      post 'uploads', to: 'uploads#create', as: :uploads
    end
  end
end

# Admin: the "Digital asset" tab on products and the ownership panel on users.
Spree::Core::Engine.add_routes do
  namespace :admin, path: Spree.admin_path do
    resources :products, only: [] do
      resources :digital_assets, except: :show do
        member do
          post :publish
          post :retire
          delete 'files/:attachment_id', action: :remove_file, as: :remove_file
        end
      end
    end
    resources :users, only: [] do
      resources :digital_ownerships, only: :create do
        member { post :revoke }
      end
    end
  end
end

# Creators: applications, the creator portal API and the public digital summary of a product.
Spree::Core::Engine.add_routes do
  namespace :api, defaults: { format: 'json' } do
    namespace :v1 do
      resource :creator_application, only: %i[show create destroy]
      get 'creator', to: 'creator#show', as: :creator
      namespace :creator do
        get 'sales', to: 'sales#index', as: :sales
        get 'payouts', to: 'payouts#index', as: :payouts
        resources :products, only: %i[index show create update destroy] do
          member { post :submit }
        end
      end
      get 'products/:slug/digital_summary', to: 'digital_summaries#show', as: :product_digital_summary
    end
  end

  namespace :admin, path: Spree.admin_path do
    resources :creator_applications, only: %i[index show] do
      member do
        post :approve
        post :reject
      end
    end
    resources :creator_accounts, only: %i[index edit update] do
      member do
        post :suspend
        post :reinstate
        post :revoke
      end
    end
    resources :creator_reviews, only: %i[index show] do
      member do
        post :approve
        post :request_changes
        post :reject
      end
    end
    resources :creator_earnings, only: :index do
      post :void, on: :member
    end
    resources :creator_payouts, only: %i[index new create]
  end
end

# Affiliate program: click tracking, order attribution, the affiliate's own API and the admin tab.
Spree::Core::Engine.add_routes do
  namespace :api, defaults: { format: 'json' } do
    namespace :v1 do
      post 'affiliate/clicks', to: 'affiliate_clicks#create', as: :affiliate_clicks
      patch 'orders/current/affiliate', to: 'order_affiliates#update', as: :current_order_affiliate
      resource :affiliate, only: %i[show create update], controller: 'affiliate' do
        get :stats
        get :commissions
        get :payouts
        get :code_available
      end
    end
  end

  # Not /admin/affiliates: the spree_reffiliate gem's admin pages live there, and its
  # admin_affiliate_commissions route name is taken too.
  namespace :admin, path: Spree.admin_path do
    resources :affiliate_accounts, only: %i[index show update] do
      member do
        post :approve
        post :reject
        post :suspend
        post :reinstate
      end
    end
    resources :affiliate_commissions, only: :index, as: :affiliate_account_commissions do
      member { post :void }
    end
    resources :affiliate_payouts, only: %i[index new create]
  end
end

# AI backing tracks: the app's endpoints and the generator's webhook.
Spree::Core::Engine.add_routes do
  namespace :api, defaults: { format: 'json' } do
    namespace :v1 do
      # The token rides in the query (?webhook_token=), which filter_parameters masks in the log.
      post 'user_tracks/webhook', to: 'user_track_webhooks#create', as: :user_track_webhook
      resources :user_tracks, only: %i[index show create destroy] do
        collection do
          get :styles
          get :moods
          get :quota
        end
        member do
          post :variation
          get :audio
          get :audio_url
        end
      end
    end
  end
end

# Customer chat and visitor tracking: the storefront widget's public API (Chat, Visitors).
Spree::Core::Engine.add_routes do
  namespace :api, defaults: { format: 'json' } do
    namespace :v1 do
      namespace :storefront do
        post 'visits', to: 'visits#create', as: :visits
        get 'chat', to: 'chat#show', as: :chat
        get 'chat/messages', to: 'chat#messages', as: :chat_messages
        post 'chat/messages', to: 'chat#create_message'
        post 'chat/read', to: 'chat#read', as: :chat_read
        get 'chat/resume', to: 'chat#resume', as: :chat_resume
      end
    end
  end
end

# Menu builder: location tabs and one nested tree of items per location (Spree::Admin::MenusController).
Spree::Core::Engine.add_routes do
  namespace :admin, path: Spree.admin_path do
    get 'menus', to: 'menus#index', as: :menus
    post 'menus/locations', to: 'menus#create_location', as: :menus_locations
    patch 'menus/locations/:id', to: 'menus#update_location', as: :menus_location
    delete 'menus/locations/:id', to: 'menus#destroy_location', as: nil
    scope 'menus/:location_id', constraints: { location_id: /\d+/ }, defaults: { format: :json } do
      get 'tree', to: 'menus#tree', as: :menus_tree
      patch 'tree', to: 'menus#move', as: nil
      post 'items', to: 'menus#create_item', as: :menus_items
      patch 'items/:id', to: 'menus#update_item', as: :menus_item
      delete 'items/:id', to: 'menus#destroy_item', as: nil
    end
  end
end

# Customer inbox: conversations, the chat and the customer's context (Spree::Admin::InboxController).
Spree::Core::Engine.add_routes do
  namespace :admin, path: Spree.admin_path do
    get 'inbox', to: 'inbox#index', as: :inbox
    scope 'inbox', defaults: { format: :json } do
      get 'summary', to: 'inbox#summary', as: :inbox_summary
      get 'conversations', to: 'inbox#conversations', as: :inbox_conversations
      get 'conversations/:id', to: 'inbox#show', as: :inbox_conversation
      patch 'conversations/:id', to: 'inbox#update', as: nil
      get 'conversations/:id/messages', to: 'inbox#messages', as: :inbox_conversation_messages
      post 'conversations/:id/messages', to: 'inbox#reply', as: nil
      post 'conversations/:id/read', to: 'inbox#read', as: :inbox_conversation_read
    end
  end
end

# Visitors: who is on the storefront now, their carts and visits (Spree::Admin::VisitorsController).
Spree::Core::Engine.add_routes do
  namespace :admin, path: Spree.admin_path do
    get 'visitors', to: 'visitors#index', as: :visitors
    get 'visitors/carts', to: 'visitors#carts', as: :visitor_carts
    get 'visitors/:id', to: 'visitors#show', as: :visitor
    post 'visitors/:id/conversation', to: 'visitors#conversation', as: :visitor_conversation
  end
end

# Product reviews: read and write endpoints. Contract: docs/plans/2026-11-26-reviews-api-contract.md.
Spree::Core::Engine.add_routes do
  namespace :api, defaults: { format: 'json' } do
    namespace :v1 do
      get 'products/:product_id/review_summary', to: 'product_reviews#summary', as: :product_review_summary
      get 'products/:product_id/reviews', to: 'product_reviews#index', as: :product_reviews_list
      get 'products/:product_id/review_form', to: 'account_reviews#form', as: :product_review_form
      get 'account/reviewables', to: 'account_reviews#reviewables', as: :account_reviewables
      get 'account/reviews', to: 'account_reviews#index', as: :account_reviews
      # M4 email link (review request token). :review_token, since the API reads params[:token] as an API key.
      get 'review_requests/:review_token', to: 'review_requests#show', as: :review_request_link
      post 'review_requests/:review_token/opt_out', to: 'review_requests#opt_out', as: :review_request_opt_out
      # M7 AI summaries: service endpoints for the storefront's summarizer (admin API key).
      namespace :admin do
        get 'review_summaries/stale', to: 'review_summaries#stale', as: :stale_review_summaries
        get 'products/:product_id/reviews_for_summary', to: 'review_summaries#reviews_for_summary',
                                                         as: :product_reviews_for_summary
        put 'review_summaries/:product_id', to: 'review_summaries#update', as: :review_summary
      end
      resources :reviews, only: %i[create update destroy] do
        post :votes, on: :member
      end
      # M5 store reviews.
      get 'store_reviews/summary', to: 'store_reviews#summary', as: :store_review_summary
      get 'store_reviews/form', to: 'store_reviews#form', as: :store_review_form
      resources :store_reviews, only: %i[index create update]
      # M6 product questions.
      get 'products/:product_id/questions', to: 'product_questions#index', as: :product_questions_list
      post 'products/:product_id/questions', to: 'product_questions#create', as: :product_questions_create
    end
  end
end

# M8: Google product review feed. Public XML, served outside /api (Feeds::GoogleProductReviewsController).
Rails.application.routes.draw do
  get 'feeds/google/product_reviews', to: 'feeds/google_product_reviews#show', as: :google_product_reviews_feed,
                                      defaults: { format: 'xml' }, constraints: { format: 'xml' }
end

# Product reviews: admin (Reviews menu).
Spree::Core::Engine.add_routes do
  namespace :admin do
    resources :reviews, only: %i[index show] do
      collection do
        post :bulk
      end
      member do
        post :publish
        post :reject
        post :hide
        post :reply
        post :change_channel
        delete :photo, action: :destroy_photo
      end
    end
    # reviews-admin-routes: more review admin routes go below this line
    # M7: Regenerate on the product Reviews tab (marks the AI summary stale, asks the storefront).
    resources :products, only: [] do
      resources :product_reviews, only: [], path: 'reviews' do
        collection { post :regenerate_ai_summary }
      end
    end
    # Reviews > Questions (M6): the product question queue and its answer form.
    resources :product_questions, path: 'questions', only: %i[index show] do
      member do
        post :answer
        post :reject
        delete 'answers/:answer_id', action: :destroy_answer, as: :destroy_answer
      end
    end
    resources :review_requests, only: %i[index]
    # Product "Reviews" tab: /admin/products/:product_id/reviews (stats, AI summary, that product's reviews).
    resources :products, only: [] do
      resources :product_reviews, only: :index, path: 'reviews' do
        collection { post :toggle_ai_summary }
      end
    end
    resource :review_settings, only: %i[show edit update]
    resources :review_attributes, path: 'review_questions', except: :show do
      collection { post :update_positions }
    end
  end
end
