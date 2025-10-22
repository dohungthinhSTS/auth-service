#!/bin/bash

# Auth Service Setup Script

set -e

echo "======================================"
echo "  Auth Service Setup"
echo "======================================"
echo ""

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if Docker is running
if ! docker info > /dev/null 2>&1; then
    echo "❌ Docker is not running. Please start Docker and try again."
    exit 1
fi

echo -e "${GREEN}✓${NC} Docker is running"

# Create network if it doesn't exist
echo ""
echo "Creating Docker network..."
if docker network inspect medicalcloud-network >/dev/null 2>&1; then
    echo -e "${GREEN}✓${NC} Network 'medicalcloud-network' already exists"
else
    docker network create medicalcloud-network
    echo -e "${GREEN}✓${NC} Network 'medicalcloud-network' created"
fi

# Copy environment file if it doesn't exist
echo ""
echo "Setting up environment..."
if [ ! -f .env ]; then
    if [ -f env.example ]; then
        cp env.example .env
        echo -e "${GREEN}✓${NC} Created .env file from env.example"
        echo -e "${YELLOW}⚠${NC}  Please update .env with your configuration"
    else
        echo -e "${YELLOW}⚠${NC}  env.example not found, skipping .env creation"
    fi
else
    echo -e "${GREEN}✓${NC} .env file already exists"
fi

# Build Docker images
echo ""
echo "Building Docker images..."
docker-compose build
echo -e "${GREEN}✓${NC} Docker images built"

# Start services
echo ""
echo "Starting services..."
docker-compose up -d
echo -e "${GREEN}✓${NC} Services started"

# Wait for database
echo ""
echo "Waiting for database..."
sleep 5

# Create and migrate database
echo ""
echo "Setting up database..."
docker-compose exec -T auth-service rails db:create db:migrate
echo -e "${GREEN}✓${NC} Database created and migrated"

# Show status
echo ""
echo "======================================"
echo "  Setup Complete!"
echo "======================================"
echo ""
echo "Services running:"
echo "  • Auth Service:  http://localhost:3001"
echo "  • PostgreSQL:    localhost:5433"
echo "  • Redis:         localhost:6381"
echo ""
echo "View logs:"
echo "  docker-compose logs -f"
echo ""
echo "Stop services:"
echo "  docker-compose down"
echo ""

