# frozen_string_literal: true

require 'apartment/elevators/generic'

# Helper method for non-restricted paths (e.g., admin subdomain)
def non_restricted_paths
  [ENV.fetch('ACTIVE_ADMIN_SUBDOMAIN', nil)]
end

class HeaderElevator < Apartment::Elevators::Generic
  def parse_tenant_name(request)
    # Check if subdomain is in non-restricted list (like admin panel)
    if non_restricted_paths.any?(request.host.split('.').first)
      return 'public'
    end

    # Parse HTTP headers into a normalized hash
    headers = parse_headers(request)
    Rails.logger.info "Tenant lookup headers: #{headers}"

    # Priority 1: X-Company-Name header
    if headers['X-Company-Name'].present?
      subdomain_normalized = normalize_text(headers['X-Company-Name'])
      tenant = find_tenant_by_subdomain_or_name(subdomain_normalized)
      return tenant.schema_name if tenant.present?
    end

    # Priority 2: If no X-Medical-Tenant-Id and no tenant_id param, keep current tenant
    return Apartment::Tenant.current if headers['X-Medical-Tenant-Id'].nil? && request.params['tenant_id'].nil?

    # Priority 3: X-Medical-Tenant-Id header
    if headers['X-Medical-Tenant-Id'].present?
      tenant = find_tenant_by_subdomain_or_name(headers['X-Medical-Tenant-Id'])
      return tenant.schema_name if tenant.present?
    end

    # Priority 4: tenant_id parameter fallback
    request.params['tenant_id'].presence
  end

  private

  # Parse HTTP headers into a readable format
  def parse_headers(request)
    Hash[*request.env.select { |k, _v| k.start_with? 'HTTP_' }
                     .collect { |k, v| [k.sub(/^HTTP_/, ''), v] }
                     .collect { |k, v| [k.split('_').collect(&:capitalize).join('-'), v] }
                     .sort
                     .flatten]
  end

  # Normalize text for tenant lookup (same as backend API)
  def normalize_text(text)
    return text if text.blank?

    # Remove accents and special characters, convert to lowercase
    text.to_s
        .unicode_normalize(:nfkd)
        .encode('ASCII', undef: :replace, invalid: :replace, replace: '')
        .gsub(/[^\w\s-]/, '')
        .gsub(/\s+/, '_')
        .gsub(/-+/, '_')
        .downcase
        .strip
  end

  # Find tenant by subdomain or normalized alternative name
  def find_tenant_by_subdomain_or_name(identifier)
    normalized = normalize_text(identifier)

    Tenant.kept.find_by(subdomain: normalized) ||
    Tenant.kept.find_by(subdomain: identifier) ||
    Tenant.kept.where("name ILIKE ?", identifier).first
  end
end
