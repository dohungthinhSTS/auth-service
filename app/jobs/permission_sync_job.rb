# frozen_string_literal: true

class PermissionSyncJob
  include Sidekiq::Job

  sidekiq_options queue: 'sync', retry: 3

  def perform(permission_data, tenant_schema)
    Rails.logger.info "Syncing permission: #{permission_data['subject']}:#{permission_data['action']} in tenant: #{tenant_schema}"

    # Switch to tenant schema
    Apartment::Tenant.switch!(tenant_schema)

    permission = Permission.find_or_initialize_by(
      subject: permission_data['subject'],
      action: permission_data['action']
    )

    permission.assign_attributes(
      description: permission_data['description'],
      service_name: permission_data['service_name'] || 'backend_api'
    )

    if permission.save
      # Sync to roles if provided
      sync_permission_to_roles(permission, permission_data['roles']) if permission_data['roles'].present?

      Rails.logger.info "✓ Permission #{permission.permission_string} synced successfully"
    else
      Rails.logger.error "✗ Failed to sync permission: #{permission.errors.full_messages.join(', ')}"
      raise "Failed to sync permission: #{permission.errors.full_messages.join(', ')}"
    end
  rescue Apartment::TenantNotFound => e
    Rails.logger.error "Tenant not found: #{tenant_schema}"
    raise
  rescue => e
    Rails.logger.error "Error syncing permission: #{e.message}"
    raise
  ensure
    # Switch back to public schema
    Apartment::Tenant.switch!('public')
  end

  private

  def sync_permission_to_roles(permission, role_names)
    role_names.each do |role_name|
      role = Role.find_or_create_by!(name: role_name)
      role.permissions << permission unless role.permissions.include?(permission)
    end
  end
end
