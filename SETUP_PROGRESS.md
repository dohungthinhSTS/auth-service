# Auth Service - Implementation Progress

## ✅ Completed Tasks

### 1. Docker & Infrastructure
- ✅ Created Rails 7 API project
- ✅ Configured Docker with `ruby:3.2.1-slim`
- ✅ Set up PostgreSQL database (port 5433)
- ✅ Set up Redis cache (port 6381)
- ✅ Configured Sidekiq for background jobs
- ✅ Fixed compatibility issues (logger, gems)
- ✅ Service running successfully on port 3001

### 2. Database Schema
**Migrations created and ran successfully:**

```
20251022045842_create_tenants.rb
20251022045850_create_users.rb
20251022045900_create_roles.rb
20251022045901_create_permissions.rb
20251022045902_create_roles_permissions.rb
20251022045903_create_users_roles.rb
20251022045906_create_refresh_tokens.rb
```

**Tables created:**
- `tenants` (public schema) - stores tenant information
- `users` (tenant schema) - user accounts with authentication
- `roles` (tenant schema) - role definitions
- `permissions` (tenant schema) - permission definitions
- `roles_permissions` - many-to-many relationship
- `users_roles` - many-to-many relationship
- `refresh_tokens` - JWT refresh token storage

### 3. Multi-Tenancy Configuration
- ✅ Configured `ros-apartment` gem for schema-based multi-tenancy
- ✅ Created custom `HeaderElevator` for tenant switching via:
  - `X-Tenant-ID` HTTP header (preferred for APIs)
  - Subdomain fallback
- ✅ Excluded `Tenant` model from tenant schemas (stays in public)
- ✅ Configured dynamic tenant loading

### 4. Models Implemented
**All models created with full functionality:**

#### Tenant Model (`app/models/tenant.rb`)
- Schema validation and uniqueness
- Automatic schema creation/deletion via callbacks
- Tenant switching methods (`switch!`, `within`)
- Soft delete support via `discard` gem

#### User Model (`app/models/user.rb`)
- Secure password with `has_secure_password`
- Email validation and uniqueness
- Role and permission associations
- Sign-in tracking (IP, timestamps, count)
- Permission checking methods
- Token management
- Soft delete support

#### Role Model (`app/models/role.rb`)
- Permission associations
- Name normalization
- Permission assignment/removal methods
- Permission string generation

#### Permission Model (`app/models/permission.rb`)
- Subject/action validation
- Service name tracking
- String format support (`subject:action`)
- Role assignment methods
- Attribute normalization

#### RefreshToken Model (`app/models/refresh_token.rb`)
- Secure token generation
- Expiration handling (30 days)
- Revocation support
- Active/expired/revoked scopes
- Automatic cleanup methods

### 5. JWT Authentication Service
Created `JwtService` (`app/services/jwt_service.rb`):

**Features:**
- Access token generation (15 min expiration)
- Refresh token generation (30 days expiration)
- Token verification and decoding
- User info and permissions embedded in token
- Tenant context in token
- Error handling

**Token Payload Structure:**
```ruby
# Access Token
{
  user_id: 123,
  email: "user@example.com",
  tenant: "tenant_schema",
  permissions: ["user:read", "user:update"],
  roles: ["admin"],
  type: "access",
  exp: 1234567890,
  iat: 1234567890
}

# Refresh Token
{
  user_id: 123,
  tenant: "tenant_schema",
  type: "refresh",
  exp: 1234567890,
  iat: 1234567890
}
```

## 📋 Next Steps

### 6. API Controllers (In Progress)
Need to create:
- `AuthController` - login, register, logout, refresh
- `PermissionsController` - sync permissions from other services
- `UsersController` - user management
- Base controller with JWT middleware

### 7. Authentication Middleware
- JWT verification middleware
- Tenant context setting
- Permission checking helper

### 8. Data Migration Service
- Sync tenants from backend API
- Sync users from backend API  
- Sync roles and permissions
- Bidirectional sync support

### 9. Sidekiq Background Jobs
- `TenantSyncJob` - sync tenant data
- `UserSyncJob` - sync user data
- `PermissionSyncJob` - sync permissions
- Scheduled cleanup jobs (expired tokens)

### 10. Testing
- RSpec setup
- Model tests
- Controller tests
- Service tests
- Integration tests

## 🔗 Endpoints to Implement

```
POST   /api/v1/auth/register    - Create new user account
POST   /api/v1/auth/login       - Authenticate and get tokens
POST   /api/v1/auth/refresh     - Refresh access token
DELETE /api/v1/auth/logout      - Revoke refresh token
GET    /api/v1/auth/me          - Get current user info
GET    /api/v1/auth/permissions - Get user permissions

POST   /api/v1/admin/permissions/sync - Sync permissions from service
GET    /api/v1/admin/tenants         - List tenants
POST   /api/v1/admin/tenants         - Create tenant

GET    /health                   - Health check endpoint
```

## 🧪 Testing the Current Setup

### Check Service Status
```bash
curl -I http://localhost:3001
```

### Access Rails Console
```bash
docker-compose exec auth-service rails console
```

### Test Tenant Creation
```ruby
tenant = Tenant.create!(
  schema_name: 'test_tenant',
  name: 'Test Tenant',
  subdomain: 'test'
)

# Switch to tenant and create user
tenant.within do
  user = User.create!(
    email: 'admin@test.com',
    password: 'password123',
    first_name: 'Admin',
    last_name: 'User'
  )
  
  # Create role and permission
  role = Role.create!(name: 'admin', description: 'Administrator')
  permission = Permission.create!(
    subject: 'user',
    action: 'manage',
    service_name: 'auth'
  )
  
  role.add_permission(permission)
  user.roles << role
  
  puts user.formatted_permissions
end
```

### Test JWT Generation
```ruby
tenant = Tenant.first
tenant.within do
  user = User.first
  access_token = JwtService.encode_access_token(user, tenant.schema_name)
  puts "Access Token: #{access_token}"
  
  # Verify token
  payload = JwtService.verify_access_token(access_token)
  puts payload
end
```

## 📊 Current Status

- **Infrastructure**: ✅ 100% Complete
- **Database Schema**: ✅ 100% Complete
- **Multi-Tenancy**: ✅ 100% Complete
- **Models**: ✅ 100% Complete
- **JWT Service**: ✅ 100% Complete
- **API Controllers**: 🚧 0% Complete
- **Data Migration**: 🚧 0% Complete
- **Background Jobs**: 🚧 0% Complete
- **Tests**: 🚧 0% Complete

**Overall Progress: ~50% Complete**

## 🚀 Quick Commands

```bash
# Start services
cd /Users/thinhdo/Projects/auth-service
docker-compose up -d

# View logs
docker-compose logs -f auth-service

# Rails console
docker-compose exec auth-service rails console

# Run migrations
docker-compose exec auth-service rails db:migrate

# Generate migration
docker-compose exec auth-service rails generate migration MigrationName

# Run tests (when implemented)
docker-compose exec auth-service rspec

# Access database
docker-compose exec auth-db psql -U postgres -d auth_service_development
```

## 📝 Notes

- All services use the `medicalcloud-network` for communication
- Database persists in `auth-service_auth-db-data` volume
- Redis data in `auth-service_auth-redis-data` volume
- Gems cached in `auth-service_bundle-cache` volume
- JWT secret must be set via `JWT_SECRET_KEY` environment variable
- Default JWT expiration: 15 minutes (access), 30 days (refresh)

## 🔐 Security Considerations

- Passwords hashed with BCrypt via `has_secure_password`
- JWT tokens signed with HS256 algorithm
- Refresh tokens have revocation support
- Soft delete for users and tenants (audit trail)
- Sign-in tracking for security monitoring
- Token expiration and cleanup mechanisms

## 🌐 Environment Variables

Required in `.env`:
```
JWT_SECRET_KEY=your-secret-key-here
DATABASE_URL=postgresql://postgres:postgres@auth-db:5432/auth_service_development
REDIS_URL=redis://auth-redis:6379/0
```

Generate JWT secret:
```bash
docker-compose exec auth-service rails secret
```

