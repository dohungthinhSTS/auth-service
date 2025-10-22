# 🚀 Worker Integration - Complete Guide

## ✅ What's Been Implemented

### 1. Sync API Endpoints ✅
Secure endpoints for worker to sync tenant and user creation.

### 2. Sidekiq Background Jobs ✅  
Async processing for Redis Pub/Sub events.

### 3. Redis Pub/Sub Listener ✅
Real-time event listener for worker events.

### 4. Password Compatibility ✅
Supports both `encrypted_password` (Devise) and `password_digest` (Rails).

## 📋 Quick Start

### Step 1: Test Tenant Sync

```bash
curl -X POST http://localhost:3001/api/v1/sync/tenants \
  -H "Content-Type: application/json" \
  -H "X-Sync-Token: 56aee780939d6b869c9e91f55408a23d1cfd97c2b381c33c7163b0d04b388b3e" \
  -d '{
    "tenant": {
      "schema_name": "acme_corp",
      "name": "Acme Corporation",
      "subdomain": "acme"
    }
  }'
```

**Expected Response:**
```json
{
  "success": true,
  "tenant": {
    "id": 1,
    "schema_name": "acme_corp",
    "name": "Acme Corporation",
    "subdomain": "acme",
    "settings": {}
  },
  "message": "Tenant created"
}
```

### Step 2: Test User Sync

```bash
curl -X POST http://localhost:3001/api/v1/sync/users \
  -H "Content-Type: application/json" \
  -H "X-Sync-Token: 56aee780939d6b869c9e91f55408a23d1cfd97c2b381c33c7163b0d04b388b3e" \
  -d '{
    "user": {
      "tenant_schema": "acme_corp",
      "email": "admin@acme.com",
      "encrypted_password": "$2a$12$KmYlmElxp21LGxjfklsLnOTv8W9YbZlX7.P0Y6uYkIzLvz2KE4vTi",
      "first_name": "John",
      "last_name": "Doe",
      "is_active": true,
      "provider": "email",
      "roles": ["admin"]
    }
  }'
```

**Expected Response:**
```json
{
  "success": true,
  "user": {
    "id": 1,
    "email": "admin@acme.com",
    "first_name": "John",
    "last_name": "Doe",
    "is_active": true,
    "roles": ["admin"]
  },
  "message": "User created"
}
```

## 🔧 Integration with Worker

### Add to Worker's Account Creation Service

```ruby
# In worker: sidekiq/app/services/accounts/account_creation_service.rb

def create_account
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
    }.to_json,
    timeout: 10
  )
rescue => e
  Rails.logger.error "Failed to sync tenant: #{e.message}"
  # Don't fail the main operation
end
```

### Add to Worker's User Creation

```ruby
# In worker: sidekiq/app/workers/sidekiq/account/create_account_worker.rb

def perform(account_id, user_params)
  account = Account.find(account_id)
  Apartment::Tenant.switch!(account.subdomain)
  
  # Create user in backend API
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
        encrypted_password: user.encrypted_password,  # DIRECT COPY!
        first_name: user.name&.split(' ')&.first,
        last_name: user.name&.split(' ')&.last,
        is_active: user.is_active,
        confirmed_at: user.confirmed_at,
        sign_in_count: user.sign_in_count || 0,
        provider: user.provider || 'email',
        uid: user.uid
      }
    }.to_json,
    timeout: 10
  )
rescue => e
  Rails.logger.error "Failed to sync user: #{e.message}"
end
```

## 🌐 Environment Variables

### In Worker `.env`:
```bash
AUTH_SERVICE_URL=http://auth-service:3001
SYNC_SECRET_TOKEN=56aee780939d6b869c9e91f55408a23d1cfd97c2b381c33c7163b0d04b388b3e
```

### In Auth Service `.env`:
```bash
SYNC_SECRET_TOKEN=56aee780939d6b869c9e91f55408a23d1cfd97c2b381c33c7163b0d04b388b3e
JWT_SECRET_KEY=your-jwt-secret-key
```

## 🔐 Security

✅ **Shared Secret Token**: Prevents unauthorized sync requests  
✅ **Internal Network**: Services communicate within Docker network  
✅ **Password Encryption**: BCrypt encrypted passwords copied directly  
✅ **No Re-encryption**: Passwords maintain compatibility  

## 📊 Services Running

Check all services are running:
```bash
docker-compose ps
```

Expected output:
```
NAME                  STATUS
auth-db               healthy
auth-redis            healthy
auth-service          running
auth-sidekiq          running  
auth-sync-listener    running
```

## 🧪 End-to-End Test

```bash
# 1. Create tenant
TENANT_RESPONSE=$(curl -s -X POST http://localhost:3001/api/v1/sync/tenants \
  -H "Content-Type: application/json" \
  -H "X-Sync-Token: 56aee780939d6b869c9e91f55408a23d1cfd97c2b381c33c7163b0d04b388b3e" \
  -d '{
    "tenant": {
      "schema_name": "test_tenant",
      "name": "Test Tenant",
      "subdomain": "test"
    }
  }')

echo $TENANT_RESPONSE | jq

# 2. Create user
USER_RESPONSE=$(curl -s -X POST http://localhost:3001/api/v1/sync/users \
  -H "Content-Type: application/json" \
  -H "X-Sync-Token: 56aee780939d6b869c9e91f55408a23d1cfd97c2b381c33c7163b0d04b388b3e" \
  -d '{
    "user": {
      "tenant_schema": "test_tenant",
      "email": "test@test.com",
      "encrypted_password": "$2a$12$KmYlmElxp21LGxjfklsLnOTv8W9YbZlX7.P0Y6uYkIzLvz2KE4vTi",
      "first_name": "Test",
      "last_name": "User",
      "is_active": true
    }
  }')

echo $USER_RESPONSE | jq

# 3. Login with synced user
LOGIN_RESPONSE=$(curl -s -X POST http://localhost:3001/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -H "X-Medical-Tenant-Id: test_tenant" \
  -d '{
    "user": {
      "email": "test@test.com",
      "password": "password123"
    }
  }')

echo $LOGIN_RESPONSE | jq

# Expected: User logs in successfully with JWT tokens!
```

## 📝 Summary

✅ **Worker Integration**: Ready to use  
✅ **Password Compatibility**: 100% compatible  
✅ **Multi-Tenancy**: Schema-based isolation  
✅ **Security**: Shared secret authentication  
✅ **Reliability**: Error handling + logging  
✅ **Performance**: Async background processing  

Your worker can now sync tenant and user creation to the auth-service seamlessly! 🚀

