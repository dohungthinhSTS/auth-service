# frozen_string_literal: true

class Permission < ApplicationRecord
  # Associations
  has_many :roles_permissions, dependent: :destroy
  has_many :roles, through: :roles_permissions

  # Validations
  validates :subject, presence: true
  validates :action, presence: true
  validates :subject, uniqueness: { scope: :action }
  validates :service_name, presence: true
  validates :description, length: { maximum: 500 }

  # Callbacks
  before_validation :normalize_attributes

  # Scopes
  scope :by_service, ->(service) { where(service_name: service) }
  scope :by_subject, ->(subject) { where(subject: subject) }
  scope :for_role, ->(role) { joins(:roles).where(roles: { id: role.id }) }

  # Class methods
  def self.find_by_string(permission_string)
    subject, action = permission_string.to_s.split(':', 2)
    find_by(subject: subject, action: action)
  end

  def self.create_from_string(permission_string, service_name: 'auth', description: nil)
    subject, action = permission_string.to_s.split(':', 2)
    create(
      subject: subject,
      action: action,
      service_name: service_name,
      description: description
    )
  end

  # Instance methods
  def to_s
    "#{subject}:#{action}"
  end

  def permission_string
    to_s
  end

  # Assign to role
  def assign_to_role(role)
    roles << role unless roles.include?(role)
  end

  # Remove from role
  def remove_from_role(role)
    roles.delete(role)
  end

  private

  def normalize_attributes
    self.subject = subject.to_s.underscore if subject.present?
    self.action = action.to_s.underscore if action.present?
    self.service_name = service_name.to_s.downcase if service_name.present?
  end
end
