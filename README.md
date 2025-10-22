# Auth Service

Central authentication and authorization microservice for Medical Cloud Platform.

## Overview

The Auth Service provides:
- JWT-based authentication
- User management
- Role-based access control (RBAC)
- Permission management
- Multi-tenancy (schema-based with Apartment gem)
- Token management & refresh
- Login audit logs

**Port**: 3001  
**Database**: PostgreSQL (port 5433)  
**Cache**: Redis (port 6381)

## Quick Start

### Option 1: Docker Compose (Recommended)

#### Standalone Auth Service

```bash
# Copy environment file
cp env.example .env

# Start services
docker-compose up

# Access
# Auth Service: http://localhost:3001
# PostgreSQL: localhost:5433
# Redis: localhost:6381
```

#### Integrated with Backend API

```bash
# From backend API directory
cd /Users/thinhdo/Projects/medicalcloud_backend_api

# Start all services (backend API + auth service)
docker-compose -f docker-compose.integrated.yml up

# Access
# Backend API: http://localhost:3000
# Auth Service: http://localhost:3001
```

### Option 2: Local Development

```bash
# Install dependencies
bundle install

# Setup database
rails db:create db:migrate db:seed

# Start server
rails s -p 3001
```

## Environment Variables

Create a `.env` file:

```bash
# Database
DATABASE_URL=postgresql://postgres:postgres@auth-db:5432/auth_service_development

# Redis
REDIS_URL=redis://auth-redis:6379/0

# JWT
JWT_SECRET_KEY=your-secret-key-change-in-production
JWT_EXPIRATION_HOURS=24
REFRESH_TOKEN_EXPIRATION_DAYS=30

# Rails
RAILS_ENV=development
RAILS_LOG_TO_STDOUT=true

# Backend API (for sync)
BACKEND_API_URL=http://backend-api:3000
```

## API Endpoints

### Authentication

```bash
# Login
POST /api/v1/auth/login
{
  "email": "user@example.com",
  "password": "password"
}

# Verify Token
POST /api/v1/auth/verify
{
  "token": "jwt_token_here"
}

# Refresh Token
POST /api/v1/auth/refresh
{
  "refresh_token": "refresh_token_here"
}

# Logout
POST /api/v1/auth/logout
Headers: Authorization: Bearer <token>
```

### Users

```bash
# List Users
GET /api/v1/users
Headers: Authorization: Bearer <token>

# Create User
POST /api/v1/users
{
  "email": "newuser@example.com",
  "password": "password",
  "name": "John Doe",
  "role_ids": [1, 2]
}
```

### Permissions

```bash
# Sync Permissions (from other services)
POST /api/v1/permissions/sync
{
  "service_name": "patient-service",
  "permissions": [
    {
      "subject_class": "Patient",
      "action": "read",
      "description": "View patient details"
    }
  ]
}

# Check Permission
POST /api/v1/permissions/check
{
  "user_id": 1,
  "service_name": "patient-service",
  "subject_class": "Patient",
  "action": "read"
}
```

## Database Schema

See `docs/AUTH_SERVICE_SPECIFICATION.md` for complete schema.

### Core Tables

- `accounts` - Tenants (shared schema)
- `users` - User accounts (per-tenant schema)
- `roles` - User roles (per-tenant schema)
- `permissions` - System permissions (per-tenant schema)
- `users_roles` - User-role assignments
- `permissions_roles` - Role-permission assignments
- `refresh_tokens` - JWT refresh tokens
- `login_logs` - Login audit trail

## Multi-Tenancy

Uses **Apartment** gem for schema-based multi-tenancy:

```ruby
# Switch tenant context
Apartment::Tenant.switch!('hospital_a')

# Now all queries use hospital_a schema
User.all  # Returns users for hospital_a only
```

## Testing

```bash
# Run all tests
bundle exec rspec

# Run specific test
bundle exec rspec spec/models/user_spec.rb

# With coverage
bundle exec rspec --format documentation
```

## Docker Commands

```bash
# Build image
docker-compose build

# Start services
docker-compose up

# Start in background
docker-compose up -d

# View logs
docker-compose logs -f auth-service

# Stop services
docker-compose down

# Reset everything (including data)
docker-compose down -v

# Run migrations
docker-compose exec auth-service rails db:migrate

# Rails console
docker-compose exec auth-service rails console

# Create admin user
docker-compose exec auth-service rails runner "
  Apartment::Tenant.switch!('public')
  Account.create!(subdomain: 'admin', name: 'Admin')
  Apartment::Tenant.switch!('admin')
  User.create!(
    email: 'admin@example.com',
    password: 'password',
    name: 'Admin User'
  )
"
```

## Troubleshooting

### Database Connection Error

```bash
# Check if database is running
docker-compose ps

# Restart database
docker-compose restart auth-db

# Check logs
docker-compose logs auth-db
```

### Redis Connection Error

```bash
# Check if Redis is running
docker-compose ps

# Test connection
docker-compose exec auth-redis redis-cli ping
```

### Bundle Install Fails

```bash
# Clear bundle cache
docker-compose down
docker volume rm auth-service_bundle-cache
docker-compose build --no-cache
```

## Architecture

```
┌─────────────────┐
│    Frontend     │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  API Gateway    │ (Port 8000)
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  Auth Service   │ (Port 3001)
│  - JWT Auth     │
│  - User Mgmt    │
│  - Permissions  │
└─────┬───────┬───┘
      │       │
      ▼       ▼
  ┌────┐  ┌──────┐
  │ DB │  │Redis │
  └────┘  └──────┘
```

## Documentation

- [Complete Specification](../medicalcloud_backend_api/docs/AUTH_SERVICE_SPECIFICATION.md)
- [Phase 1: Build Guide](../medicalcloud_backend_api/docs/AUTH_SERVICE_PHASE1_BUILD.md)
- [Phase 2: Data Migration](../medicalcloud_backend_api/docs/AUTH_SERVICE_PHASE2_DATA_MIGRATION.md)
- [Phase 3: Cutover](../medicalcloud_backend_api/docs/AUTH_SERVICE_PHASE3_CUTOVER.md)
- [Phase 4: Cleanup](../medicalcloud_backend_api/docs/AUTH_SERVICE_PHASE4_CLEANUP.md)

## License

Proprietary - Medical Cloud Platform
