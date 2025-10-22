# frozen_string_literal: true

class Tenant < ApplicationRecord
  include Discard::Model

  # Validations
  validates :schema_name, presence: true, uniqueness: true, format: { with: /\A[a-z0-9_]+\z/ }
  validates :name, presence: true
  validates :subdomain, uniqueness: true, allow_nil: true, format: { with: /\A[a-z0-9-]+\z/ }

  # Callbacks
  after_create :create_tenant_schema
  before_destroy :drop_tenant_schema

  # Scopes
  scope :by_schema_name, ->(schema_name) { where(schema_name: schema_name) }

  # Class methods
  def self.switch_to(tenant_or_schema_name)
    schema = tenant_or_schema_name.is_a?(Tenant) ? tenant_or_schema_name.schema_name : tenant_or_schema_name
    Apartment::Tenant.switch!(schema)
  end

  def self.current_tenant
    schema = Apartment::Tenant.current
    return nil if schema == 'public'

    find_by(schema_name: schema)
  end

  # Instance methods
  def switch!
    Apartment::Tenant.switch!(schema_name)
  end

  def within(&block)
    Apartment::Tenant.switch(schema_name, &block)
  end

  private

  def create_tenant_schema
    Apartment::Tenant.create(schema_name)
  rescue Apartment::TenantExists
    Rails.logger.warn("Tenant schema '#{schema_name}' already exists")
  end

  def drop_tenant_schema
    Apartment::Tenant.drop(schema_name) if Apartment::Tenant.exists?(schema_name)
  rescue Apartment::TenantNotFound
    Rails.logger.warn("Tenant schema '#{schema_name}' not found")
  end
end
