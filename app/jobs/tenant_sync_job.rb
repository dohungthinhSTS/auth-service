# frozen_string_literal: true

class TenantSyncJob
  include Sidekiq::Job

  sidekiq_options queue: 'sync', retry: 3

  def perform(tenant_data)
    Rails.logger.info "Syncing tenant: #{tenant_data['schema_name']}"

    tenant = Tenant.find_or_initialize_by(schema_name: tenant_data['schema_name'])
    tenant.assign_attributes(
      name: tenant_data['name'],
      subdomain: tenant_data['subdomain'],
      settings: tenant_data['settings'] || {}
    )

    if tenant.save
      Rails.logger.info "✓ Tenant #{tenant_data['schema_name']} synced successfully"
    else
      Rails.logger.error "✗ Failed to sync tenant: #{tenant.errors.full_messages.join(', ')}"
      raise "Failed to sync tenant: #{tenant.errors.full_messages.join(', ')}"
    end
  rescue => e
    Rails.logger.error "Error syncing tenant: #{e.message}"
    raise
  end
end
