# Worker Integration Guide - Sync to Auth Service

## Overview

When the **worker** creates tenants or users, it needs to sync that data to the **auth-service**. We provide **two approaches**:

## Approach 1: Direct API Calls (Simpler) ✅

The worker makes HTTP requests to auth-service sync endpoints.

### Setup in Worker

Add to worker's `.env`:
```bash
AUTH_SERVICE_URL=http://auth-service:3001
SYNC_SECRET_TOKEN=your-shared-secret-token-here
```

### Example: Sync Tenant from Worker

```ruby
# In worker: sidekiq/app/services/accounts/account_creation_service.rb

def create_account
  # ... existing account creation logic ...
  
  account = Account.create!(
    name: params[:name],
    subdomain: params[:subdomain]
  )
  
  # Sync to auth-service
  sync_tenant_to_auth_service(account)
  
  account
end

private

def sync_tenant_to_auth_service(account)
  HTTParty.post(
    "#{ENV['AUTH_SERVICE_URL']}/api/v1/sync/tenants",
    headers: {
      'Content-Type' => 'application/json',
      'X-Sync-Token' => ENV['SYNC_SECRET_TOKEN']
    },
    body: {
      tenant: {
        schema_name: account.subdomain,
        name: account.name,
        subdomain: account.subdomain,
        settings: {}
      }
    }.to_json
  )
rescue => e
  Rails.logger.error "Failed to sync tenant to auth-service: #{e.message}"
  # Don't fail the main operation if sync fails
  # Could retry in background job
end
```

### Example: Sync User from Worker

```ruby
# In worker: sidekiq/app/workers/sidekiq/account/create_account_worker.rb

def perform(account_id, user_params)
  account = Account.find(account_id)
  
  Apartment::Tenant.switch!(account.subdomain)
  
  # Create user in backend API database
  user = User.create!(
    email: user_params['email'],
    encrypted_password: user_params['encrypted_password'],
    name: user_params['name'],
    is_active: true
  )
  
  # Sync to auth-service
  sync_user_to_auth_service(user, account.subdomain)
end

private

def sync_user_to_auth_service(user, tenant_schema)
  HTTParty.post(
    "#{ENV['AUTH_SERVICE_URL']}/api/v1/sync/users",
    headers: {
      'Content-Type' => 'application/json',
      'X-Sync-Token' => ENV['SYNC_SECRET_TOKEN']
    },
    body: {
      user: {
        tenant_schema: tenant_schema,
        email: user.email,
        encrypted_password: user.encrypted_password,  # Copy directly!
        first_name: user.name&.split(' ')&.first,
        last_name: user.name&.split(' ')&.last,
        is_active: user.is_active,
        confirmed_at: user.confirmed_at,
        sign_in_count: user.sign_in_count || 0,
        current_sign_in_ip: user.current_sign_in_ip,
        provider: user.provider || 'email',
        uid: user.uid
      }
    }.to_json
  )
rescue => e
  Rails.logger.error "Failed to sync user to auth-service: #{e.message}"
  # Could retry with Sidekiq
  SyncUserToAuthServiceJob.perform_in(30.seconds, user.id, tenant_schema)
end
```

### API Endpoints Available

| Endpoint | Method | Purpose | Headers Required |
|----------|--------|---------|------------------|
| `/api/v1/sync/tenants` | POST | Create/update tenant | X-Sync-Token |
| `/api/v1/sync/users` | POST | Create/update user | X-Sync-Token |
| `/api/v1/sync/roles` | POST | Create/update role | X-Sync-Token |
| `/api/v1/sync/permissions` | POST | Create/update permission | X-Sync-Token |

### Response Format

**Success (201/200):**
```json
{
  "success": true,
  "tenant": {
    "id": 1,
    "schema_name": "acme",
    "name": "Acme Corp",
    "subdomain": "acme"
  },
  "message": "Tenant created"
}
```

**Error (422):**
```json
{
  "success": false,
  "errors": ["Schema name can't be blank"]
}
```

## Approach 2: Message Queue (Better for Scale) ✅

The worker publishes events to Redis, auth-service subscribes and processes.

### Setup in Worker

Add Redis publisher to worker:

```ruby
# In worker: lib/auth_service_publisher.rb

class AuthServicePublisher
  CHANNELS = {
    tenant_created: 'tenant:created',
    tenant_updated: 'tenant:updated',
    user_created: 'user:created',
    user_updated: 'user:updated',
    permission_created: 'permission:created',
    permission_updated: 'permission:updated'
  }

  def self.publish(event, data)
    channel = CHANNELS[event]
    return unless channel

    redis.publish(channel, data.to_json)
    Rails.logger.info "Published #{event} to #{channel}"
  rescue => e
    Rails.logger.error "Failed to publish #{event}: #{e.message}"
  end

  def self.redis
    @redis ||= Redis.new(url: ENV['REDIS_URL'] || 'redis://localhost:6379/0')
  end
end
```

### Example: Publish Tenant Creation

```ruby
# In worker: sidekiq/app/services/accounts/account_creation_service.rb

def create_account
  account = Account.create!(
    name: params[:name],
    subdomain: params[:subdomain]
  )
  
  # Publish event to Redis
  AuthServicePublisher.publish(:tenant_created, {
    schema_name: account.subdomain,
    name: account.name,
    subdomain: account.subdomain,
    settings: {}
  })
  
  account
end
```

### Example: Publish User Creation

```ruby
# In worker

def create_user(account_id, user_params)
  account = Account.find(account_id)
  
  Apartment::Tenant.switch!(account.subdomain)
  
  user = User.create!(user_params)
  
  # Publish event to Redis
  AuthServicePublisher.publish(:user_created, {
    tenant_schema: account.subdomain,
    email: user.email,
    encrypted_password: user.encrypted_password,
    first_name: user.name&.split(' ')&.first,
    last_name: user.name&.split(' ')&.last,
    is_active: user.is_active,
    confirmed_at: user.confirmed_at,
    sign_in_count: user.sign_in_count || 0,
    provider: user.provider || 'email',
    uid: user.uid
  })
end
```

### Start Sync Listener in Auth-Service

```bash
# In auth-service docker-compose.yml, add a sync-listener service:

auth-sync-listener:
  build:
    context: .
    dockerfile: Dockerfile
  container_name: auth-sync-listener
  command: bash -c "bundle install && bundle exec rails runner SyncListenerService.start"
  environment:
    RAILS_ENV: development
    DATABASE_URL: postgresql://postgres:postgres@auth-db:5432/auth_service_development
    REDIS_URL: redis://auth-redis:6379/0
  volumes:
    - .:/app
    - bundle-cache:/usr/local/bundle
  depends_on:
    auth-db:
      condition: service_healthy
    auth-redis:
      condition: service_healthy
  networks:
    - medicalcloud-network
  restart: unless-stopped
```

## Comparison

| Feature | API Calls | Message Queue |
|---------|-----------|---------------|
| **Complexity** | Simple | Medium |
| **Reliability** | Synchronous | Asynchronous + Retry |
| **Performance** | Blocking | Non-blocking |
| **Error Handling** | Immediate feedback | Needs monitoring |
| **Scale** | Good for low volume | Better for high volume |
| **Dependency** | Auth-service must be up | Redis must be up |

## Recommendation

**Start with Approach 1 (API Calls):**
- Simpler to implement
- Easier to debug
- Immediate error feedback
- Good for MVP

**Migrate to Approach 2 (Message Queue) when:**
- High volume of tenant/user creation
- Need better resilience
- Want to decouple services completely

## Testing

### Test Sync API Endpoint

```bash
# Generate sync token
SYNC_TOKEN=$(openssl rand -hex 32)

# Test tenant sync
curl -X POST http://localhost:3001/api/v1/sync/tenants \
  -H "Content-Type: application/json" \
  -H "X-Sync-Token: $SYNC_TOKEN" \
  -d '{
    "tenant": {
      "schema_name": "test_company",
      "name": "Test Company",
      "subdomain": "test"
    }
  }' | jq

# Test user sync
curl -X POST http://localhost:3001/api/v1/sync/users \
  -H "Content-Type: application/json" \
  -H "X-Sync-Token: $SYNC_TOKEN" \
  -d '{
    "user": {
      "tenant_schema": "test_company",
      "email": "admin@test.com",
      "encrypted_password": "$2a$12$...",
      "first_name": "Admin",
      "last_name": "User",
      "is_active": true
    }
  }' | jq
```

### Test Message Queue

```ruby
# In Rails console (worker):
redis = Redis.new(url: 'redis://localhost:6379/0')

# Publish tenant creation
redis.publish('tenant:created', {
  schema_name: 'test_tenant',
  name: 'Test Tenant',
  subdomain: 'test'
}.to_json)

# Check auth-service logs to see if it was processed
```

## Security

### Sync Token Generation

```bash
# Generate a strong sync token
openssl rand -hex 32

# Add to both services' .env
SYNC_SECRET_TOKEN=your_generated_token_here
```

### Network Security

- Run auth-service and worker in same Docker network
- Don't expose sync endpoints publicly
- Use internal service names (e.g., `http://auth-service:3001`)

## Monitoring

### Health Check

```bash
curl http://auth-service:3001/health
```

### Check Sidekiq Queue

```ruby
# In auth-service Rails console
Sidekiq::Queue.new('sync').size  # Check pending jobs
Sidekiq::RetrySet.new.size       # Check failed jobs
```

### Redis Pub/Sub Status

```bash
# Connect to Redis
docker-compose exec auth-redis redis-cli

# Check active subscriptions
PUBSUB CHANNELS

# Monitor messages
MONITOR
```

## Error Handling

### Retry Logic

API calls can be retried in worker:
```ruby
def sync_to_auth_service_with_retry(data, max_retries: 3)
  retries = 0
  begin
    HTTParty.post(...)
  rescue => e
    retries += 1
    if retries < max_retries
      sleep(retries * 2)  # Exponential backoff
      retry
    else
      Rails.logger.error "Max retries exceeded: #{e.message}"
      # Send to error tracking (Sentry, etc.)
    end
  end
end
```

### Dead Letter Queue

For message queue, failed jobs go to Sidekiq's retry queue automatically.

## Complete Example - Worker Integration

```ruby
# In worker: config/initializers/auth_service_sync.rb

module AuthServiceSync
  def self.sync_tenant(account)
    return unless ENV['AUTH_SERVICE_URL'].present?

    HTTParty.post(
      "#{ENV['AUTH_SERVICE_URL']}/api/v1/sync/tenants",
      headers: {
        'Content-Type' => 'application/json',
        'X-Sync-Token' => ENV['SYNC_SECRET_TOKEN']
      },
      body: { tenant: tenant_attributes(account) }.to_json,
      timeout: 5
    )
  rescue => e
    Rails.logger.error "Auth Service Sync Error: #{e.message}"
    # Optionally: Queue for retry
  end

  def self.sync_user(user, tenant_schema)
    return unless ENV['AUTH_SERVICE_URL'].present?

    HTTParty.post(
      "#{ENV['AUTH_SERVICE_URL']}/api/v1/sync/users",
      headers: {
        'Content-Type' => 'application/json',
        'X-Sync-Token' => ENV['SYNC_SECRET_TOKEN']
      },
      body: { user: user_attributes(user, tenant_schema) }.to_json,
      timeout: 5
    )
  rescue => e
    Rails.logger.error "Auth Service Sync Error: #{e.message}"
  end

  private

  def self.tenant_attributes(account)
    {
      schema_name: account.subdomain,
      name: account.name,
      subdomain: account.subdomain,
      settings: {}
    }
  end

  def self.user_attributes(user, tenant_schema)
    {
      tenant_schema: tenant_schema,
      email: user.email,
      encrypted_password: user.encrypted_password,
      first_name: user.name&.split(' ')&.first,
      last_name: user.name&.split(' ')&.last,
      is_active: user.is_active,
      confirmed_at: user.confirmed_at,
      sign_in_count: user.sign_in_count || 0,
      provider: user.provider,
      uid: user.uid
    }
  end
end

# Usage in worker code:
# After creating account:
AuthServiceSync.sync_tenant(account)

# After creating user:
AuthServiceSync.sync_user(user, account.subdomain)
```

## Summary

✅ **API Sync Endpoints** - Ready to use
✅ **Sidekiq Jobs** - For async processing  
✅ **Redis Pub/Sub** - For message queue
✅ **Error Handling** - Retries + logging
✅ **Security** - Shared secret token

Choose the approach that fits your needs and implement it in your worker!

