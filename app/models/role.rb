# frozen_string_literal: true

class Role < ApplicationRecord
  # Associations
  has_many :users_roles, dependent: :destroy
  has_many :users, through: :users_roles

  has_many :roles_permissions, dependent: :destroy
  has_many :permissions, through: :roles_permissions

  # Validations
  validates :name, presence: true, uniqueness: true
  validates :description, length: { maximum: 500 }

  # Callbacks
  before_validation :normalize_name

  # Scopes
  scope :by_name, ->(name) { where(name: normalize_name_value(name)) }

  # Class methods
  def self.normalize_name_value(name)
    name.to_s.underscore
  end

  # Add permission to role
  def add_permission(permission)
    permissions << permission unless permissions.include?(permission)
  end

  # Remove permission from role
  def remove_permission(permission)
    permissions.delete(permission)
  end

  # Check if role has a specific permission
  def has_permission?(subject, action)
    permissions.exists?(subject: subject, action: action)
  end

  # Get all permission strings
  def permission_strings
    permissions.pluck(:subject, :action).map { |s, a| "#{s}:#{a}" }
  end

  private

  def normalize_name
    self.name = self.class.normalize_name_value(name) if name.present?
  end
end
