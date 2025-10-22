# Docker Setup Guide - Auth Service + Backend API

**Created**: October 2025  
**Status**: Ready to Use

---

## 🎉 What We Created

✅ **Auth Service** - New Rails API microservice (Port 3001)  
✅ **Docker Configuration** - Complete containerization  
✅ **Integrated Setup** - Works seamlessly with Backend API  
✅ **Setup Scripts** - One-command deployment  

---

## 📁 Project Structure

```
/Users/thinhdo/Projects/
├── auth-service/                           # New auth microservice
│   ├── Dockerfile                          # Alpine-based Ruby 3.2.1
│   ├── docker-compose.yml                  # Standalone setup
│   ├── Gemfile                             # Dependencies (JWT, Apartment, etc.)
│   ├── setup.sh                            # One-command setup
│   ├── env.example                         # Environment template
│   ├── README.md                           # Complete documentation
│   └── config/
│       └── database.yml                    # Docker-ready config
│
└── medicalcloud_backend_api/
    ├── docker-compose.yml                  # Original backend setup
    ├── docker-compose.integrated.yml       # 🆕 Backend + Auth integrated
    └── setup-integrated.sh                 # 🆕 One-command integrated setup
```

---

## 🚀 Quick Start Options

### Option 1: Standalone Auth Service (for testing)

```bash
cd /Users/thinhdo/Projects/auth-service

# Run setup script
./setup.sh

# Or manually:
docker-compose up -d
```

**Access:**
- Auth Service: http://localhost:3001
- PostgreSQL: localhost:5433
- Redis: localhost:6381

### Option 2: Integrated with Backend API (recommended)

```bash
cd /Users/thinhdo/Projects/medicalcloud_backend_api

# Run integrated setup
./setup-integrated.sh

# Or manually:
docker-compose -f docker-compose.integrated.yml up -d
```

**Access:**
- Backend API: http://localhost:3000
- Auth Service: http://localhost:3001
- All databases and Redis instances

---

## 📋 What Each Setup Includes

### Standalone Auth Service

```yaml
Services:
  auth-db:         PostgreSQL 14 (port 5433)
  auth-redis:      Redis 7 (port 6381)
  auth-service:    Rails API (port 3001)
  auth-sidekiq:    Background jobs

Volumes:
  auth-db-data:    Persistent database
  auth-redis-data: Persistent cache
  bundle-cache:    Gem cache

Network:
  medicalcloud-network: Shared network
```

### Integrated Setup (Backend + Auth)

```yaml
Services:
  # Backend API Services (existing)
  db:              PostgreSQL 11 (port 5434)
  db_16:           PostgreSQL 16 (port 5435)
  redis:           Redis 7 (port 6380)
  redis_stack:     Redis Stack (port 6387)
  redis_cli:       Redis CLI
  tenant:          Backend API (port 3000)
  
  # Auth Service (new)
  auth-db:         PostgreSQL 14 (port 5433)
  auth-redis:      Redis 7 (port 6381)
  auth-service:    Auth API (port 3001)
  auth-sidekiq:    Background jobs

Network:
  medicalcloud-network: All services communicate
```

---

## 🔧 Configuration Files

### 1. Dockerfile (auth-service/Dockerfile)

```dockerfile
FROM ruby:3.2.1-alpine

# Installs: build tools, PostgreSQL client, Node.js
# Optimized for M1/M2 Macs (alpine-based)
# Exposes port 3001
```

### 2. Docker Compose (auth-service/docker-compose.yml)

- Separate database for auth-service
- Separate Redis for tokens/cache
- Health checks for reliability
- Volume mounts for development
- Automatic DB creation and migration

### 3. Integrated Compose (backend/docker-compose.integrated.yml)

- All backend services + auth service
- Shared network for inter-service communication
- Environment variables for service URLs
- Proper service dependencies

### 4. Database Config (auth-service/config/database.yml)

- Uses DATABASE_URL environment variable
- Works with Docker out of the box
- Connection pooling configured
- Fallback to localhost for local dev

---

## 🎯 Common Commands

### Start Services

```bash
# Standalone auth-service
cd /Users/thinhdo/Projects/auth-service
docker-compose up -d

# Integrated (backend + auth)
cd /Users/thinhdo/Projects/medicalcloud_backend_api
docker-compose -f docker-compose.integrated.yml up -d

# View logs
docker-compose logs -f auth-service
docker-compose -f docker-compose.integrated.yml logs -f
```

### Stop Services

```bash
# Standalone
docker-compose down

# Integrated
docker-compose -f docker-compose.integrated.yml down

# Stop and remove volumes (reset everything)
docker-compose down -v
```

### Database Operations

```bash
# Run migrations
docker-compose exec auth-service rails db:migrate

# Rails console
docker-compose exec auth-service rails console

# Create database from scratch
docker-compose exec auth-service rails db:drop db:create db:migrate

# Seed data
docker-compose exec auth-service rails db:seed
```

### Debugging

```bash
# View logs
docker-compose logs auth-service
docker-compose logs auth-db
docker-compose logs auth-redis

# Follow logs in real-time
docker-compose logs -f auth-service

# Check running containers
docker-compose ps

# Restart service
docker-compose restart auth-service

# Rebuild image
docker-compose build auth-service
docker-compose up -d auth-service
```

---

## 🔍 Verification

### Check Services Are Running

```bash
# Check all containers
docker ps

# Should see:
# - auth-service (port 3001)
# - auth-db (port 5433)
# - auth-redis (port 6381)

# Test API
curl http://localhost:3001/health

# Test database connection
docker-compose exec auth-db psql -U postgres -d auth_service_development -c "SELECT 1;"

# Test Redis
docker-compose exec auth-redis redis-cli ping
```

### Test API Endpoints

```bash
# Health check
curl http://localhost:3001/health

# Once you implement the auth endpoints:
curl -X POST http://localhost:3001/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{
    "email": "test@example.com",
    "password": "password"
  }'
```

---

## 🌐 Network Configuration

The services use a **shared Docker network** for communication:

```bash
# Create network (done automatically by setup scripts)
docker network create medicalcloud-network

# Inspect network
docker network inspect medicalcloud-network

# Services can communicate using service names:
# - backend-api → http://auth-service:3001
# - auth-service → http://tenant:3005
```

---

## 📦 Gemfile Configuration

The auth-service Gemfile includes:

```ruby
# Authentication & Authorization
gem "bcrypt"          # Password hashing
gem "jwt"             # JSON Web Tokens

# Multi-tenancy
gem "apartment"       # Schema-based multi-tenancy

# Database & Cache
gem "pg"              # PostgreSQL
gem "redis"           # Redis cache
gem "connection_pool" # Redis connection pooling

# Background Jobs
gem "sidekiq"         # Background processing

# API
gem "rack-cors"       # CORS support
gem "httparty"        # HTTP client

# Development & Testing
gem "rspec-rails"     # Testing framework
gem "factory_bot_rails" # Test factories
gem "faker"           # Fake data
gem "pry-rails"       # Better console
```

---

## 🚨 Troubleshooting

### Port Already in Use

```bash
# Check what's using the port
lsof -i :3001

# Stop the process or change port in docker-compose.yml
ports:
  - "3002:3001"  # Change left side to different port
```

### Database Connection Failed

```bash
# Check if database is running
docker-compose ps auth-db

# Check logs
docker-compose logs auth-db

# Restart database
docker-compose restart auth-db

# Recreate database
docker-compose down
docker-compose up -d auth-db
```

### Bundle Install Fails

```bash
# Clear bundle cache
docker-compose down
docker volume rm auth-service_bundle-cache

# Rebuild without cache
docker-compose build --no-cache auth-service
```

### Network Issues

```bash
# Recreate network
docker network rm medicalcloud-network
docker network create medicalcloud-network

# Restart all services
docker-compose -f docker-compose.integrated.yml down
docker-compose -f docker-compose.integrated.yml up -d
```

---

## 📚 Next Steps

### 1. Implement Auth Service (Week 1-6)

Follow the detailed specifications:
- [AUTH_SERVICE_SPECIFICATION.md](medicalcloud_backend_api/docs/AUTH_SERVICE_SPECIFICATION.md)
- [AUTH_SERVICE_PHASE1_BUILD.md](medicalcloud_backend_api/docs/AUTH_SERVICE_PHASE1_BUILD.md)

Create the models, controllers, and services as documented.

### 2. Test Locally

```bash
# Start integrated environment
cd /Users/thinhdo/Projects/medicalcloud_backend_api
./setup-integrated.sh

# Access Rails console
docker-compose -f docker-compose.integrated.yml exec auth-service rails console

# Test authentication flow
# (implement as per specification)
```

### 3. Deploy API Gateway

Follow [API_GATEWAY_SPECIFICATION.md](medicalcloud_backend_api/docs/API_GATEWAY_SPECIFICATION.md)

### 4. Data Migration

Follow [AUTH_SERVICE_PHASE2_DATA_MIGRATION.md](medicalcloud_backend_api/docs/AUTH_SERVICE_PHASE2_DATA_MIGRATION.md)

---

## 📖 Additional Resources

- [Auth Service README](auth-service/README.md)
- [Microservices Overview](medicalcloud_backend_api/docs/README_MICROSERVICES.md)
- [Complete Service Index](medicalcloud_backend_api/docs/MICROSERVICES_SPECIFICATIONS_INDEX.md)

---

## ✅ Summary

You now have:

✅ **Working Docker Setup** - All services containerized  
✅ **Integrated Environment** - Backend API + Auth Service  
✅ **Development Ready** - Volume mounts for live development  
✅ **Production Pattern** - Same structure for staging/production  
✅ **One-Command Setup** - Easy for team members  

### To Start Development:

```bash
# 1. Start integrated environment
cd /Users/thinhdo/Projects/medicalcloud_backend_api
./setup-integrated.sh

# 2. Open your IDE to auth-service
code /Users/thinhdo/Projects/auth-service

# 3. Start implementing following the specs
# See: docs/AUTH_SERVICE_SPECIFICATION.md

# 4. Changes are live-reloaded (volume mounted)
# No need to rebuild for code changes!
```

---

**Happy Coding! 🚀**

