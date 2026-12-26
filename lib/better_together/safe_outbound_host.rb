# frozen_string_literal: true

require 'faraday'
require 'resolv'
require 'ipaddr'

module BetterTogether
  # Resolves a hostname and refuses it when any address is private, loopback,
  # link-local or otherwise reserved. Used before outbound requests whose target a
  # tenant controls (OpenID Connect issuer discovery and the endpoints it names).
  # DNS can still change between this check and the connection (rebinding); the
  # check narrows the SSRF surface, it does not replace network egress rules.
  module SafeOutboundHost
    class UnsafeHost < StandardError; end

    # Exact host names an operator has chosen to trust although they are private, such as a staging issuer.
    ALLOWLIST_ENV = 'BETTER_TOGETHER_OIDC_PRIVATE_ISSUER_HOSTS'
    # Never allowed, listed or not: link-local addresses hold cloud metadata services.
    LINK_LOCAL_RANGES = [IPAddr.new('169.254.0.0/16'), IPAddr.new('fe80::/10')].freeze

    module_function

    def assert_public!(host) # rubocop:disable Naming/PredicateMethod
      raise UnsafeHost, 'blank host' if host.blank?
      return true if allowlisted?(host)

      addresses = literal_address(host) || Resolv.getaddresses(host.to_s)
      raise UnsafeHost, 'host does not resolve' if addresses.empty?

      addresses.each do |address|
        raise UnsafeHost, 'host resolves to a non-public address' if private_address?(address)
      end
      true
    end

    def allowlisted?(host)
      name = normalize(host)
      return false unless ENV.fetch(ALLOWLIST_ENV, '').split(/[\s,]+/).any? { |entry| normalize(entry) == name }

      addresses = literal_address(host) || Resolv.getaddresses(host.to_s)
      return false if addresses.empty? || addresses.any? { |address| link_local?(address) }

      Rails.logger.info("SafeOutboundHost: #{name} admitted by #{ALLOWLIST_ENV}")
      true
    end

    def normalize(host)
      host.to_s.downcase.delete_suffix('.')
    end

    def link_local?(address)
      ip = IPAddr.new(address.to_s)
      ip = ip.native if ip.ipv4_mapped?
      LINK_LOCAL_RANGES.any? { |range| range.include?(ip) }
    rescue IPAddr::InvalidAddressError
      true
    end

    def public_host?(host)
      assert_public!(host)
    rescue UnsafeHost
      false
    end

    def private_address?(address)
      ip = IPAddr.new(address.to_s)
      ip = ip.native if ip.ipv4_mapped?
      SafeFederationUrlValidator::PRIVATE_RANGES.any? { |range| range.include?(ip) }
    rescue IPAddr::InvalidAddressError
      true
    end

    def literal_address(host)
      IPAddr.new(host.to_s)
      [host.to_s]
    rescue IPAddr::InvalidAddressError
      nil
    end

    # Faraday middleware: checks every request URL (discovery, JWKS, token endpoints).
    class Guard < Faraday::Middleware
      def call(env)
        SafeOutboundHost.assert_public!(env.url.host)
        @app.call(env)
      end
    end
  end
end
