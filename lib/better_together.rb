# frozen_string_literal: true

require 'better_together/version'
require 'better_together/adapter_registry'
require 'better_together/profiling'
require 'better_together/platform_settings_registry'
require 'better_together/cookie_policy'
require 'better_together/consent'
require 'better_together/geocoding'
require 'better_together/engine'
require 'better_together/sitemap_helper'
require 'better_together/mcp'

# Convenience setters and getters for the engine
module BetterTogether # rubocop:disable Metrics/ModuleLength
  mattr_accessor :base_url,
                 :adapter_registry,
                 :content_safety_orchestrator_command,
                 :inbound_email_ingress_password,
                 :new_user_password_path,
                 :route_scope_path,
                 :user_class,
                 :user_confirmation_path

  # Thread-safe flag to skip navigation touch callbacks during bulk operations
  thread_mattr_accessor :skip_navigation_touches
  self.skip_navigation_touches = false

  # Host app extension: proc evaluated inside `namespace :v1 do` in the engine routes.
  # Usage in host app initializer:
  #   BetterTogether.api_v1_routes_extension = proc do
  #     jsonapi_resources :wayfinders
  #   end
  mattr_accessor :api_v1_routes_extension

  # Host app extension: proc evaluated inside `namespace :federation do` in the
  # engine routes. Same usage pattern as api_v1_routes_extension above.
  mattr_accessor :federation_routes_extension

  # Additional OpenAPI/Swagger endpoints to register in the rswag UI.
  # Usage: BetterTogether.swagger_additional_endpoints << ['/my-app/api/docs/v1/swagger.yaml', 'My App API V1']
  mattr_accessor :swagger_additional_endpoints

  # When true, requests for hostnames with no active PlatformDomain get a 404
  # instead of falling back to the host platform. See PlatformContextMiddleware.
  # Single-platform installs (one local platform) are never affected.
  mattr_accessor :authorize_hosts_from_domains
  self.authorize_hosts_from_domains = true

  mattr_accessor :fail_closed_unknown_hosts
  self.fail_closed_unknown_hosts = !Rails.env.test? if defined?(Rails)
  # Extra zones (besides the host platform's primary domain) in which a platform steward may request a
  # subdomain, for example ['communityengine.app']. Operators are not limited by it.
  mattr_accessor :platform_domain_zones
  self.platform_domain_zones = []
  # First labels a steward may never request under an allowed zone. Hosts append their own live names.
  mattr_accessor :reserved_domain_labels
  self.reserved_domain_labels = %w[
    www admin api app apps auth login sso oauth mail email smtp imap pop mx ns ns1 ns2 dns ftp sftp ssh git
    static assets cdn media files status help support docs blog shop store billing pay payments dashboard
    staging stage test dev demo internal localhost root host hosts platform platforms operator mgmt manage
  ].freeze
  mattr_accessor :head_tag_providers
  mattr_accessor :third_party_tracking_exclusions
  # Vocabularies for settlement statuses and external identifiers. Hosts append their own, for example
  # BetterTogether.settlement_municipal_statuses += %w[local_service_district]
  mattr_accessor :settlement_municipal_statuses
  self.settlement_municipal_statuses = %w[city town village municipality unincorporated]
  mattr_accessor :settlement_incorporated_statuses
  self.settlement_incorporated_statuses = %w[city town village municipality]
  mattr_accessor :settlement_identifier_schemes
  self.settlement_identifier_schemes = %w[wikidata osm_relation]
  # Settlement weather. Hosts may turn it off; when on, it still needs an enabled source with
  # an enabled location before any weather job is queued or any weather surface renders.
  # Default on; operators turn it off with BETTER_TOGETHER_WEATHER_ENABLED=false.
  mattr_accessor :weather_enabled
  self.weather_enabled = !%w[false 0 off no].include?(ENV.fetch('BETTER_TOGETHER_WEATHER_ENABLED', 'true').to_s.downcase)

  # Official hazard alerts. Hosts may turn them off; when on, nothing runs until a source is loaded.
  mattr_accessor :hazard_alerts_enabled
  self.hazard_alerts_enabled =
    !%w[false 0 off no].include?(ENV.fetch('BETTER_TOGETHER_HAZARD_ALERTS_ENABLED', 'true').to_s.downcase)
  # :gem (engine migrations run in place) or :install (copied into db/migrate); recorded by the installer
  mattr_accessor :host_migrations_mode
  self.host_migrations_mode = :gem
  mattr_accessor :registered_content_security_policy_sources
  mattr_accessor :content_security
  self.swagger_additional_endpoints = []
  self.head_tag_providers = {}
  self.third_party_tracking_exclusions = {}
  self.registered_content_security_policy_sources = Hash.new { |hash, key| hash[key] = [] }
  self.adapter_registry = BetterTogether::AdapterRegistry.new

  ADAPTER_GROUPS = %i[
    error_reporting
    queue
    cache
    throttling
    storage
    smtp
    search
    metrics
    publishing
    spatial
    tenancy
    llm
    embeddings
    translation
    mapping
    federation
  ].freeze

  class << self # rubocop:disable Metrics/ClassLength
    def register_adapter(group, name = nil, adapter = nil, &)
      adapter_registry.register(group, name, adapter, &)
    end

    def adapters_for(group)
      adapter_registry.adapters_for(group)
    end

    def adapter_for(group, name = nil)
      adapter_registry.adapter_for(group, name)
    end

    def clear_adapters!(group = nil)
      adapter_registry.clear!(group)
    end

    def dispatch_to_adapters(group, *, **)
      adapter_registry.dispatch(group, *, **)
    end

    def register_error_reporter(name = nil, reporter = nil, &block)
      adapter = reporter || block
      register_adapter(:error_reporting, name, adapter)
    end

    def register_llm_adapter(name = nil, adapter = nil, &)
      register_adapter(:llm, name, adapter, &)
    end

    def clear_llm_adapters!
      clear_adapters!(:llm)
    end

    def register_embedding_adapter(name = nil, adapter = nil, &)
      register_adapter(:embeddings, name, adapter, &)
    end

    def clear_embedding_adapters!
      clear_adapters!(:embeddings)
    end

    def clear_error_reporters!
      clear_adapters!(:error_reporting)
    end

    def report_error(exception, context: {})
      return default_error_reporter(exception, context:) if adapters_for(:error_reporting).blank?

      dispatch_to_adapters(:error_reporting, exception, context:)
    end

    def llm_chat(prompt:, adapter_name: nil, **options)
      entry = adapter_for(:llm, adapter_name || options[:provider])
      return entry.fetch(:adapter).call(prompt:, **options) if entry.present?

      BetterTogether::Llm::DefaultAdapter.new.call(prompt:, **options)
    end

    def embed_text(text, adapter_name: nil, **options)
      entry = adapter_for(:embeddings, adapter_name || options[:provider])
      return entry.fetch(:adapter).call(text, **options) if entry.present?

      BetterTogether::Embeddings::DefaultAdapter.new.call(text, **options)
    end

    def llm_available?(identifier: nil, platform: Current.platform)
      robot = resolve_llm_robot(identifier:, platform:)
      llm_provider_available?(robot:)
    end

    def llm_provider_available?(robot: nil, provider: nil)
      normalized_provider = provider.presence || robot&.llm_provider || ENV.fetch('BETTER_TOGETHER_LLM_PROVIDER', 'openai')

      case normalized_provider.to_s
      when 'openai'
        openai_credentials_present?
      when 'ollama'
        true
      else
        adapter_for(:llm, normalized_provider).present?
      end
    end

    def openai_credentials_present?
      ENV.fetch('OPENAI_API_KEY', nil).present? || ENV.fetch('OPENAI_ACCESS_TOKEN', nil).present?
    end

    def translation_available?(platform: Current.platform)
      llm_available?(identifier: 'translation', platform:)
    end

    def inbound_email_password
      inbound_email_ingress_password.presence || ENV.fetch('RAILS_INBOUND_EMAIL_PASSWORD', nil)
    end

    def content_safety_orchestrator_command
      @@content_safety_orchestrator_command.presence ||
        ENV.fetch('BETTER_TOGETHER_CONTENT_SAFETY_ORCHESTRATOR_COMMAND', nil)
    end

    def base_path
      BetterTogether::Engine.routes.find_script_name({})
    end

    def base_path_with_locale(locale: I18n.locale)
      "#{base_path}#{locale}"
    end

    # The URL root for a platform: its primary domain (or stored host_url), and only when there is
    # no platform the configured global base_url. Outside a request, pass the platform explicitly.
    def platform_base_url(platform = ::Current.platform)
      platform&.resolved_host_url.presence || base_url
    end

    def base_url_with_locale(locale: I18n.locale, platform: ::Current.platform)
      "#{platform_base_url(platform)}/#{locale}"
    end

    def route_scope_path
      @@route_scope_path || 'bt'
    end

    def new_user_password_url(platform: ::Current.platform)
      platform_base_url(platform) + new_user_password_path
    end

    def new_user_password_path
      return @@new_user_password_path if @@new_user_password_path.present?

      ::BetterTogether::Engine.routes.url_helpers.new_user_password_path(locale: I18n.locale)
    end

    def user_class
      @@user_class.constantize
    end

    def user_confirmation_path
      return @@user_confirmation_path if @@user_confirmation_path.present?

      ::BetterTogether::Engine.routes.url_helpers.user_confirmation_path(locale: I18n.locale)
    end

    def user_confirmation_url(platform: ::Current.platform)
      platform_base_url(platform) + user_confirmation_path
    end

    def register_head_tag_provider(key, callable = nil, &block)
      provider = callable || block
      raise ArgumentError, 'provider must respond to call' unless provider.respond_to?(:call)

      head_tag_providers[key.to_sym] = provider
    end

    # Extensions and host apps add their own reasons to keep a page away from third-party vendors.
    # The block receives the controller and returns true to exclude the request.
    def register_third_party_tracking_exclusion(key, callable = nil, &block)
      rule = callable || block
      raise ArgumentError, 'rule must respond to call' unless rule.respond_to?(:call)

      third_party_tracking_exclusions[key.to_sym] = rule
    end

    def register_content_security_policy_sources(directive, *sources)
      directive_sources = registered_content_security_policy_sources[directive.to_sym]

      sources.flatten.compact.each do |source|
        directive_sources << source unless directive_sources.include?(source)
      end
    end

    private

    def default_error_reporter(exception, context: {})
      return unless defined?(Rails) && Rails.respond_to?(:error) && Rails.error.respond_to?(:report)

      Rails.error.report(exception, handled: true, severity: :error, context:)
    end

    def resolve_llm_robot(identifier:, platform:)
      return unless identifier.present? && defined?(BetterTogether::Robot)

      BetterTogether::Robot.resolve(identifier:, platform:)
    end
  end
end
