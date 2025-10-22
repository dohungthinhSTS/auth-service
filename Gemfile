source "https://rubygems.org"
git_source(:github) { |repo| "https://github.com/#{repo}.git" }

ruby "3.2.1"

# Rails
gem "rails", "~> 7.0.4", ">= 7.0.4.2"

# Logger (required for Rails 7 + Alpine)
gem "logger", "~> 1.6"

# Database
gem "pg", "~> 1.1"

# Web Server (M1/M2 compatible)
gem "puma", "~> 6.0"

# Authentication & Authorization
gem "bcrypt", "~> 3.1.7"
gem "jwt", "~> 2.7"

# Multi-tenancy (Rails 7 compatible - schema-based)
gem 'ros-apartment', require: 'apartment'

# Soft delete
gem "discard", "~> 1.2"

# Redis
gem "redis", "~> 5.0"
gem "connection_pool", "~> 2.4"

# Background jobs
gem "sidekiq", "~> 7.0"

# CORS
gem "rack-cors"

# HTTP client
gem "httparty", "~> 0.21"

# Boot optimization
gem "bootsnap", require: false

# Windows timezone data
gem "tzinfo-data", platforms: %i[ mingw mswin x64_mingw jruby ]

group :development, :test do
  gem "debug", platforms: %i[ mri mingw x64_mingw ]
  gem "rspec-rails", "~> 6.0"
  gem "factory_bot_rails", "~> 6.2"
  gem "faker", "~> 3.2"
  gem "pry-rails"
end

group :development do
  gem "annotate"
end

group :test do
  gem "shoulda-matchers", "~> 5.3"
  gem "database_cleaner-active_record"
end
