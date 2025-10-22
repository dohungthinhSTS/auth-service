# frozen_string_literal: true

module Api
  module V1
    class AuthController < ActionController::API
      before_action :authenticate_request!, only: [:me, :logout]
      before_action :validate_tenant, only: [:login, :register]

      # POST /api/v1/auth/register
      def register
        user = User.new(register_params)

        if user.save
          access_token = JwtService.encode_access_token(user, current_tenant_schema)
          refresh_token = create_refresh_token(user)

          render_success({
            user: user_response(user),
            access_token: access_token,
            refresh_token: refresh_token.token,
            expires_in: JwtService::ACCESS_TOKEN_EXPIRATION.to_i
          }, :created)
        else
          render json: { errors: user.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # POST /api/v1/auth/login
      def login
        user = User.kept.find_by(email: login_params[:email]&.downcase)

        unless user&.authenticate(login_params[:password])
          return render json: { error: 'Invalid email or password' }, status: :unauthorized
        end

        unless user.active?
          return render json: { error: 'Account is inactive' }, status: :forbidden
        end

        # Track sign in
        user.track_sign_in!(request.remote_ip)

        # Generate tokens
        access_token = JwtService.encode_access_token(user, current_tenant_schema)
        refresh_token = create_refresh_token(user)

        render_success({
          user: user_response(user),
          access_token: access_token,
          refresh_token: refresh_token.token,
          expires_in: JwtService::ACCESS_TOKEN_EXPIRATION.to_i
        })
      end

      # POST /api/v1/auth/refresh
      def refresh
        refresh_token_string = params[:refresh_token]
        return render json: { error: 'Refresh token required' }, status: :bad_request unless refresh_token_string

        # Verify refresh token JWT
        payload = JwtService.verify_refresh_token(refresh_token_string)
        return render json: { error: 'Invalid refresh token' }, status: :unauthorized unless payload

        # Find and validate refresh token in database
        refresh_token = RefreshToken.active.find_by(token: refresh_token_string)
        return render json: { error: 'Refresh token not found or expired' }, status: :unauthorized unless refresh_token

        # Switch to tenant context
        Apartment::Tenant.switch!(payload[:tenant])

        user = refresh_token.user
        return render json: { error: 'User not found or inactive' }, status: :unauthorized unless user&.active?

        # Generate new access token
        access_token = JwtService.encode_access_token(user, payload[:tenant])

        render_success({
          access_token: access_token,
          expires_in: JwtService::ACCESS_TOKEN_EXPIRATION.to_i
        })
      end

      # DELETE /api/v1/auth/logout
      def logout
        refresh_token_string = params[:refresh_token]

        if refresh_token_string
          refresh_token = current_user.refresh_tokens.find_by(token: refresh_token_string)
          refresh_token&.revoke!
        else
          # Revoke all tokens if no specific token provided
          current_user.revoke_all_tokens
        end

        render_success({ message: 'Logged out successfully' })
      end

      # GET /api/v1/auth/me
      def me
        render_success({ user: user_response(current_user) })
      end

      # GET /api/v1/auth/permissions
      def permissions
        authenticate_request!

        render_success({
          permissions: current_user.formatted_permissions,
          roles: current_user.roles.pluck(:name)
        })
      end

      private

      def register_params
        params.require(:user).permit(:email, :password, :password_confirmation, :first_name, :last_name)
      end

      def login_params
        params.require(:user).permit(:email, :password)
      end

      def validate_tenant
        tenant_header = request.headers['X-Medical-Tenant-Id'] || request.headers['X-Company-Name']

        if tenant_header.blank?
          return render json: { error: 'Tenant header required (X-Medical-Tenant-Id or X-Company-Name)' },
                        status: :bad_request
        end
      end

      def current_tenant_schema
        Apartment::Tenant.current
      end

      def create_refresh_token(user)
        # Generate JWT refresh token
        jwt_refresh_token = JwtService.encode_refresh_token(user, current_tenant_schema)

        # Store in database for revocation tracking
        user.refresh_tokens.create!(
          token: jwt_refresh_token,
          user_agent: request.user_agent,
          ip_address: request.remote_ip
        )
      end

      def user_response(user)
        {
          id: user.id,
          email: user.email,
          first_name: user.first_name,
          last_name: user.last_name,
          full_name: user.full_name,
          is_active: user.is_active,
          roles: user.roles.pluck(:name),
          permissions: user.formatted_permissions,
          created_at: user.created_at,
          updated_at: user.updated_at
        }
      end

      def current_user
        @current_user
      end

      def authenticate_request!
        token = request.headers['Authorization']&.split(' ')&.last
        return render json: { error: 'Token missing' }, status: :unauthorized unless token

        payload = JwtService.verify_access_token(token)
        return render json: { error: 'Invalid token' }, status: :unauthorized unless payload

        Apartment::Tenant.switch!(payload[:tenant])
        @current_user = User.kept.find_by(id: payload[:user_id])

        unless @current_user&.active?
          return render json: { error: 'User not found or inactive' }, status: :unauthorized
        end
      end

      def render_success(data, status = :ok)
        render json: data, status: status
      end
    end
  end
end
