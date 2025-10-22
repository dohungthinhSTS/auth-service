# frozen_string_literal: true

# Redis Pub/Sub listener for syncing data from worker
# Usage: Run as a separate process alongside Rails
#   bin/rails runner SyncListenerService.start
class SyncListenerService
  CHANNELS = {
    tenant_created: 'tenant:created',
    tenant_updated: 'tenant:updated',
    user_created: 'user:created',
    user_updated: 'user:updated',
    permission_created: 'permission:created',
    permission_updated: 'permission:updated'
  }.freeze

  def self.start
    new.start
  end

  def start
    Rails.logger.info "Starting Sync Listener Service..."
    Rails.logger.info "Listening to channels: #{CHANNELS.values.join(', ')}"

    redis.subscribe(*CHANNELS.values) do |on|
      on.message do |channel, message|
        handle_message(channel, message)
      end

      on.subscribe do |channel, subscriptions|
        Rails.logger.info "Subscribed to #{channel} (#{subscriptions} subscriptions)"
      end

      on.unsubscribe do |channel, subscriptions|
        Rails.logger.info "Unsubscribed from #{channel} (#{subscriptions} subscriptions)"
      end
    end
  rescue => e
    Rails.logger.error "Sync Listener Error: #{e.message}"
    Rails.logger.error e.backtrace.join("\n")

    # Retry connection after 5 seconds
    sleep 5
    retry
  end

  private

  def redis
    @redis ||= Redis.new(url: ENV['REDIS_URL'] || 'redis://localhost:6379/0')
  end

  def handle_message(channel, message)
    data = JSON.parse(message)
    Rails.logger.info "Received message on #{channel}: #{data.inspect}"

    case channel
    when CHANNELS[:tenant_created], CHANNELS[:tenant_updated]
      TenantSyncJob.perform_async(data)
    when CHANNELS[:user_created], CHANNELS[:user_updated]
      tenant_schema = data.delete('tenant_schema')
      UserSyncJob.perform_async(data, tenant_schema)
    when CHANNELS[:permission_created], CHANNELS[:permission_updated]
      tenant_schema = data.delete('tenant_schema')
      PermissionSyncJob.perform_async(data, tenant_schema)
    else
      Rails.logger.warn "Unknown channel: #{channel}"
    end
  rescue JSON::ParserError => e
    Rails.logger.error "Failed to parse message: #{e.message}"
  rescue => e
    Rails.logger.error "Error handling message from #{channel}: #{e.message}"
    Rails.logger.error e.backtrace.join("\n")
  end
end
