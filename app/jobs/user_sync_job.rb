# frozen_string_literal: true

class UserSyncJob
  include Sidekiq::Job

  sidekiq_options queue: 'sync', retry: 3

  def perform(user_data, tenant_schema)
    Rails.logger.info "Syncing user: #{user_data['email']} in tenant: #{tenant_schema}"

    # Switch to tenant schema
    Apartment::Tenant.switch!(tenant_schema)

    user = User.find_or_initialize_by(email: user_data['email'])

    # Set attributes
    user.assign_attributes(
      encrypted_password: user_data['encrypted_password'],
      password_digest: user_data['password_digest'],
      first_name: user_data['first_name'],
      last_name: user_data['last_name'],
      is_active: user_data['is_active'],
      confirmed_at: user_data['confirmed_at'],
      sign_in_count: user_data['sign_in_count'] || 0,
      last_sign_in_at: user_data['last_sign_in_at'],
      current_sign_in_ip: user_data['current_sign_in_ip'],
      provider: user_data['provider'] || 'email',
      uid: user_data['uid']
    )

    user.skip_password_validation = true if user_data['encrypted_password'].present?

    if user.save
      # Sync roles if provided
      sync_user_roles(user, user_data['roles']) if user_data['roles'].present?

      Rails.logger.info "✓ User #{user_data['email']} synced successfully"
    else
      Rails.logger.error "✗ Failed to sync user: #{user.errors.full_messages.join(', ')}"
      raise "Failed to sync user: #{user.errors.full_messages.join(', ')}"
    end
  rescue Apartment::TenantNotFound => e
    Rails.logger.error "Tenant not found: #{tenant_schema}"
    raise
  rescue => e
    Rails.logger.error "Error syncing user: #{e.message}"
    raise
  ensure
    # Switch back to public schema
    Apartment::Tenant.switch!('public')
  end

  private

  def sync_user_roles(user, role_names)
    role_names.each do |role_name|
      role = Role.find_or_create_by!(name: role_name)
      user.roles << role unless user.roles.include?(role)
    end
  end
end
