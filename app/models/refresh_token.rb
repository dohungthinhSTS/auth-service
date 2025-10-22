# frozen_string_literal: true

class RefreshToken < ApplicationRecord
  # Associations
  belongs_to :user

  # Validations
  validates :token, presence: true, uniqueness: true
  validates :expires_at, presence: true

  # Callbacks
  before_validation :generate_token, on: :create, if: -> { token.blank? }
  before_validation :set_expiration, on: :create, if: -> { expires_at.blank? }

  # Scopes
  scope :active, -> { where(revoked_at: nil).where('expires_at > ?', Time.current) }
  scope :expired, -> { where('expires_at <= ?', Time.current) }
  scope :revoked, -> { where.not(revoked_at: nil) }
  scope :by_user, ->(user) { where(user: user) }
  scope :by_token, ->(token) { where(token: token) }

  # Class methods
  def self.cleanup_expired
    expired.delete_all
  end

  def self.cleanup_revoked_older_than(days = 30)
    revoked.where('revoked_at < ?', days.days.ago).delete_all
  end

  # Token expiration time (30 days)
  EXPIRATION_TIME = 30.days

  # Instance methods
  def valid_token?
    !expired? && !revoked?
  end

  def expired?
    expires_at <= Time.current
  end

  def revoked?
    revoked_at.present?
  end

  def revoke!
    update!(revoked_at: Time.current)
  end

  def refresh_expiration!
    update!(expires_at: EXPIRATION_TIME.from_now)
  end

  private

  def generate_token
    self.token ||= SecureRandom.urlsafe_base64(48)
  end

  def set_expiration
    self.expires_at ||= EXPIRATION_TIME.from_now
  end
end
