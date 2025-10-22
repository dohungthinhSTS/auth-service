# frozen_string_literal: true

class User < ApplicationRecord
  include Discard::Model

  # Password encryption - support both formats for migration compatibility
  # 1. has_secure_password for new users (uses password_digest)
  # 2. Devise encrypted_password for migrated users from backend API
  has_secure_password validations: false

  # Associations
  has_many :users_roles, dependent: :destroy
  has_many :roles, through: :users_roles
  has_many :refresh_tokens, dependent: :destroy

  # Validations
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 8 }, if: -> { password.present? && !skip_password_validation }
  validates :first_name, :last_name, length: { maximum: 100 }, allow_blank: true

  # At least one password field must be present for new records
  validate :password_present, on: :create, unless: :skip_password_validation

  # Attributes
  attr_accessor :skip_password_validation

  # Callbacks
  before_validation :downcase_email
  after_discard :revoke_all_tokens

  # Scopes
  scope :by_email, ->(email) { where(email: email.downcase) }
  scope :with_roles, -> { includes(:roles) }

  # Override authenticate to support both password formats
  def authenticate(unencrypted_password)
    # Try has_secure_password format first (password_digest)
    if password_digest.present?
      return super(unencrypted_password)
    end

    # Fallback to Devise encrypted_password format
    if encrypted_password.present?
      return authenticate_with_devise(unencrypted_password) ? self : false
    end

    false
  end

  # Authenticate using Devise's encrypted_password format (BCrypt)
  def authenticate_with_devise(unencrypted_password)
    return false if encrypted_password.blank?

    BCrypt::Password.new(encrypted_password).is_password?(unencrypted_password)
  rescue BCrypt::Errors::InvalidHash
    false
  end

  # Check if user is active
  def active?
    is_active && !discarded?
  end

  # Track sign in
  def track_sign_in!(ip_address)
    update!(
      last_sign_in_at: Time.current,
      last_sign_in_ip: current_sign_in_ip,
      current_sign_in_ip: ip_address,
      sign_in_count: sign_in_count + 1
    )
  end

  # Get all permissions through roles
  def permissions
    @permissions ||= Permission
      .joins(:roles)
      .where(roles: { id: role_ids })
      .distinct
  end

  # Check if user has a specific permission
  def has_permission?(subject, action)
    permissions.exists?(subject: subject, action: action)
  end

  # Check if user has any of the roles
  def has_role?(*role_names)
    roles.where(name: role_names).exists?
  end

  # Formatted permissions for JWT
  def formatted_permissions
    permissions.map { |p| "#{p.subject}:#{p.action}" }
  end

  # User display name
  def full_name
    [first_name, last_name].compact.join(' ').presence || email
  end

  # Revoke all refresh tokens for this user
  def revoke_all_tokens
    refresh_tokens.active.update_all(revoked_at: Time.current)
  end

  private

  def downcase_email
    self.email = email.downcase if email.present?
  end

  def password_present
    return if password_digest.present? || encrypted_password.present?
    errors.add(:base, "Either password or encrypted_password must be present")
  end
end
