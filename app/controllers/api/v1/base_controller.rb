# frozen_string_literal: true

module Api
  module V1
    class BaseController < ActionController::API
      before_action :authenticate_request!

      # Handle common errors
      rescue_from ActiveRecord::RecordNotFound, with: :not_found
      rescue_from ActiveRecord::RecordInvalid, with: :unprocessable_entity
      rescue_from Apartment::TenantNotFound, with: :tenant_not_found

      protected

      # Authenticate JWT token
      def authenticate_request!
        token = extract_token_from_header
        return render_unauthorized('Token missing') unless token

        payload = JwtService.verify_access_token(token)
        return render_unauthorized('Invalid or expired token') unless payload

        @current_user = find_user_from_payload(payload)
        return render_unauthorized('User not found or inactive') unless @current_user&.active?

        # Set tenant context from token
        set_tenant_from_payload(payload)
      rescue JWT::ExpiredSignature
        render_unauthorized('Token has expired')
      rescue JWT::DecodeError => e
        render_unauthorized("Invalid token: #{e.message}")
      end

      # Current authenticated user
      def current_user
        @current_user
      end

      # Current tenant schema
      def current_tenant
        Apartment::Tenant.current
      end

      # Skip authentication for specific actions
      def skip_authentication
        # Override in controllers that have public endpoints
      end

      private

      # Extract Bearer token from Authorization header
      def extract_token_from_header
        header = request.headers['Authorization']
        return nil unless header

        header.split(' ').last if header.start_with?('Bearer ')
      end

      # Find user from JWT payload
      def find_user_from_payload(payload)
        User.kept.find_by(id: payload[:user_id])
      end

      # Set tenant context from JWT payload
      def set_tenant_from_payload(payload)
        tenant_schema = payload[:tenant]
        return if tenant_schema.blank? || tenant_schema == Apartment::Tenant.current

        Apartment::Tenant.switch!(tenant_schema)
      rescue Apartment::TenantNotFound
        Rails.logger.error("Tenant not found: #{tenant_schema}")
      end

      # Error responses
      def render_unauthorized(message = 'Unauthorized')
        render json: { error: message }, status: :unauthorized
      end

      def not_found(exception)
        render json: { error: 'Resource not found', message: exception.message }, status: :not_found
      end

      def unprocessable_entity(exception)
        render json: {
          error: 'Validation failed',
          messages: exception.record.errors.full_messages
        }, status: :unprocessable_entity
      end

      def tenant_not_found
        render json: { error: 'Tenant not found' }, status: :not_found
      end

      def render_error(message, status = :bad_request)
        render json: { error: message }, status: status
      end

      def render_success(data = {}, status = :ok)
        render json: data, status: status
      end
    end
  end
end
