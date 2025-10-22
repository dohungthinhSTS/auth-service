# frozen_string_literal: true

class HealthController < ActionController::API
  def show
    render json: {
      status: 'healthy',
      service: 'auth-service',
      version: '1.0.0',
      timestamp: Time.current.iso8601,
      database: database_status,
      redis: redis_status
    }
  end

  private

  def database_status
    ActiveRecord::Base.connection.active? ? 'connected' : 'disconnected'
  rescue
    'disconnected'
  end

  def redis_status
    Redis.new(url: ENV['REDIS_URL']).ping == 'PONG' ? 'connected' : 'disconnected'
  rescue
    'disconnected'
  end
end
