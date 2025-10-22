Rails.application.routes.draw do
  # Health check endpoint
  get '/health', to: 'health#show'

  # API v1 routes
  namespace :api do
    namespace :v1 do
      # Authentication endpoints
      post 'auth/register', to: 'auth#register'
      post 'auth/login', to: 'auth#login'
      post 'auth/refresh', to: 'auth#refresh'
      delete 'auth/logout', to: 'auth#logout'
      get 'auth/me', to: 'auth#me'
      get 'auth/permissions', to: 'auth#permissions'

      # Sync endpoints (for worker to call)
      post 'sync/tenants', to: 'sync#create_tenant'
      post 'sync/users', to: 'sync#create_user'
      post 'sync/roles', to: 'sync#create_role'
      post 'sync/permissions', to: 'sync#create_permission'
    end
  end

  # Root path
  root to: proc { [200, {}, ['Auth Service API - v1.0.0']] }
end
