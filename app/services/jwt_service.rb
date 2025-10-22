# frozen_string_literal: true

class JwtService
  # JWT configuration
  ALGORITHM = 'HS256'
  ACCESS_TOKEN_EXPIRATION = 15.minutes
  REFRESH_TOKEN_EXPIRATION = 30.days

  class << self
    # Generate access token for user
    def encode_access_token(user, tenant_schema)
      payload = {
        user_id: user.id,
        email: user.email,
        tenant: tenant_schema,
        permissions: user.formatted_permissions,
        roles: user.roles.pluck(:name),
        type: 'access',
        exp: ACCESS_TOKEN_EXPIRATION.from_now.to_i,
        iat: Time.current.to_i
      }

      JWT.encode(payload, secret_key, ALGORITHM)
    end

    # Generate refresh token for user
    def encode_refresh_token(user, tenant_schema)
      payload = {
        user_id: user.id,
        tenant: tenant_schema,
        type: 'refresh',
        exp: REFRESH_TOKEN_EXPIRATION.from_now.to_i,
        iat: Time.current.to_i
      }

      JWT.encode(payload, secret_key, ALGORITHM)
    end

    # Decode and verify token
    def decode(token)
      decoded = JWT.decode(token, secret_key, true, { algorithm: ALGORITHM })
      HashWithIndifferentAccess.new(decoded[0])
    rescue JWT::DecodeError => e
      Rails.logger.error("JWT Decode Error: #{e.message}")
      nil
    end

    # Verify access token
    def verify_access_token(token)
      payload = decode(token)
      return nil unless payload && payload[:type] == 'access'

      payload
    end

    # Verify refresh token
    def verify_refresh_token(token)
      payload = decode(token)
      return nil unless payload && payload[:type] == 'refresh'

      payload
    end

    # Check if token is expired
    def expired?(token)
      payload = decode(token)
      return true unless payload

      Time.at(payload[:exp]) < Time.current
    rescue
      true
    end

    # Extract user ID from token without verification (use with caution)
    def extract_user_id(token)
      payload = JWT.decode(token, nil, false)[0]
      payload['user_id']
    rescue
      nil
    end

    # Extract tenant from token without verification (use with caution)
    def extract_tenant(token)
      payload = JWT.decode(token, nil, false)[0]
      payload['tenant']
    rescue
      nil
    end

    private

    def secret_key
      @secret_key ||= ENV.fetch('JWT_SECRET_KEY') do
        raise 'JWT_SECRET_KEY environment variable is not set!'
      end
    end
  end
end
