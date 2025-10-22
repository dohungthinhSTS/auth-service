# frozen_string_literal: true

module Api
  module V1
    class SyncController < ActionController::API
      before_action :authenticate_sync_request!

      # POST /api/v1/sync/tenants
      def create_tenant
        tenant_data = tenant_params

        tenant = Tenant.find_or_initialize_by(schema_name: tenant_data[:schema_name])
        tenant.assign_attributes(
          name: tenant_data[:name],
          subdomain: tenant_data[:subdomain],
          settings: tenant_data[:settings] || {}
        )

        if tenant.save
          render json: {
            success: true,
            tenant: tenant_response(tenant),
            message: tenant.previously_new_record? ? 'Tenant created' : 'Tenant updated'
          }, status: tenant.previously_new_record? ? :created : :ok
        else
          render json: {
            success: false,
            errors: tenant.errors.full_messages
          }, status: :unprocessable_entity
        end
      end

      # POST /api/v1/sync/users
      def create_user
        user_data = user_params
        tenant_schema = user_data.delete(:tenant_schema)

        unless tenant_schema
          return render json: { success: false, error: 'tenant_schema required' }, status: :bad_request
        end

        # Switch to tenant schema
        Apartment::Tenant.switch!(tenant_schema)

        user = User.find_or_initialize_by(email: user_data[:email])
        user.assign_attributes(user_data.except(:roles, :permissions))
        user.skip_password_validation = true if user_data[:encrypted_password].present?

        if user.save
          # Sync roles if provided
          sync_user_roles(user, user_data[:roles]) if user_data[:roles].present?

          render json: {
            success: true,
            user: user_response(user),
            message: user.previously_new_record? ? 'User created' : 'User updated'
          }, status: user.previously_new_record? ? :created : :ok
        else
          render json: {
            success: false,
            errors: user.errors.full_messages
          }, status: :unprocessable_entity
        end
      rescue Apartment::TenantNotFound => e
        render json: { success: false, error: "Tenant not found: #{tenant_schema}" }, status: :not_found
      end

      # POST /api/v1/sync/roles
      def create_role
        role_data = role_params
        tenant_schema = role_data.delete(:tenant_schema)

        unless tenant_schema
          return render json: { success: false, error: 'tenant_schema required' }, status: :bad_request
        end

        Apartment::Tenant.switch!(tenant_schema)

        role = Role.find_or_initialize_by(name: role_data[:name])
        role.assign_attributes(description: role_data[:description])

        if role.save
          # Sync permissions if provided
          sync_role_permissions(role, role_data[:permissions]) if role_data[:permissions].present?

          render json: {
            success: true,
            role: role_response(role),
            message: role.previously_new_record? ? 'Role created' : 'Role updated'
          }, status: role.previously_new_record? ? :created : :ok
        else
          render json: {
            success: false,
            errors: role.errors.full_messages
          }, status: :unprocessable_entity
        end
      rescue Apartment::TenantNotFound => e
        render json: { success: false, error: "Tenant not found: #{tenant_schema}" }, status: :not_found
      end

      # POST /api/v1/sync/permissions
      def create_permission
        permission_data = permission_params
        tenant_schema = permission_data.delete(:tenant_schema)

        unless tenant_schema
          return render json: { success: false, error: 'tenant_schema required' }, status: :bad_request
        end

        Apartment::Tenant.switch!(tenant_schema)

        permission = Permission.find_or_initialize_by(
          subject: permission_data[:subject],
          action: permission_data[:action]
        )
        permission.assign_attributes(
          description: permission_data[:description],
          service_name: permission_data[:service_name] || 'backend_api'
        )

        if permission.save
          render json: {
            success: true,
            permission: permission_response(permission),
            message: permission.previously_new_record? ? 'Permission created' : 'Permission updated'
          }, status: permission.previously_new_record? ? :created : :ok
        else
          render json: {
            success: false,
            errors: permission.errors.full_messages
          }, status: :unprocessable_entity
        end
      rescue Apartment::TenantNotFound => e
        render json: { success: false, error: "Tenant not found: #{tenant_schema}" }, status: :not_found
      end

      private

      # Authenticate sync requests using a shared secret
      def authenticate_sync_request!
        token = request.headers['X-Sync-Token']
        expected_token = ENV['SYNC_SECRET_TOKEN']

        if expected_token.blank?
          return render json: { error: 'Sync token not configured' }, status: :internal_server_error
        end

        unless ActiveSupport::SecurityUtils.secure_compare(token.to_s, expected_token)
          render json: { error: 'Invalid sync token' }, status: :unauthorized
        end
      end

      def tenant_params
        params.require(:tenant).permit(:schema_name, :name, :subdomain, settings: {})
      end

      def user_params
        params.require(:user).permit(
          :tenant_schema, :email, :encrypted_password, :password_digest,
          :first_name, :last_name, :is_active, :confirmed_at,
          :sign_in_count, :last_sign_in_at, :current_sign_in_ip,
          :provider, :uid, roles: [], permissions: []
        )
      end

      def role_params
        params.require(:role).permit(:tenant_schema, :name, :description, permissions: [])
      end

      def permission_params
        params.require(:permission).permit(
          :tenant_schema, :subject, :action, :description, :service_name
        )
      end

      def sync_user_roles(user, role_names)
        role_names.each do |role_name|
          role = Role.find_or_create_by!(name: role_name)
          user.roles << role unless user.roles.include?(role)
        end
      end

      def sync_role_permissions(role, permission_strings)
        permission_strings.each do |perm_string|
          subject, action = perm_string.split(':', 2)
          permission = Permission.find_or_create_by!(subject: subject, action: action)
          role.permissions << permission unless role.permissions.include?(permission)
        end
      end

      def tenant_response(tenant)
        {
          id: tenant.id,
          schema_name: tenant.schema_name,
          name: tenant.name,
          subdomain: tenant.subdomain,
          settings: tenant.settings
        }
      end

      def user_response(user)
        {
          id: user.id,
          email: user.email,
          first_name: user.first_name,
          last_name: user.last_name,
          is_active: user.is_active,
          roles: user.roles.pluck(:name)
        }
      end

      def role_response(role)
        {
          id: role.id,
          name: role.name,
          description: role.description,
          permissions: role.permissions.map(&:permission_string)
        }
      end

      def permission_response(permission)
        {
          id: permission.id,
          subject: permission.subject,
          action: permission.action,
          permission_string: permission.permission_string,
          service_name: permission.service_name
        }
      end
    end
  end
end
