# frozen_string_literal: true

require 'storext'

module BetterTogether
  # Represents the host application and it's peers
  class Platform < ApplicationRecord # rubocop:disable Metrics/ClassLength
    include PlatformHost
    include PlatformRegistryDefaults
    include PlatformFederationStatus
    include PlatformCspConfiguration
    include PlatformCssBlockManagement
    include PlatformContentSlots
    include PlatformMembershipDisplay
    include PlatformWeatherSetting
    include Creatable
    include Identifier
    include Joinable
    include Metrics::Viewable
    include Permissible
    include PrimaryCommunity
    include Privacy
    include Protected
    include Billing::Billable
    include Quotas::Owner
    include Quotas::PlatformEnforcement
    include TimezoneAttributeAliasing
    include RemoveableAttachment
    include ::Storext.model

    NETWORK_VISIBILITIES = %w[private peer member public].freeze
    CONNECTION_BOOTSTRAP_STATES = %w[pending_host_request pending_review connected opted_out disabled].freeze
    FEDERATION_PROTOCOLS = %w[ce_oauth oauth2 openid_connect custom].freeze
    SOFTWARE_VARIANTS = %w[community_engine generic].freeze
    SEARCH_QUERY_ANALYTICS_MODES = %w[full hashed].freeze

    has_community

    joinable joinable_type: 'platform',
             member_type: 'person'

    has_many :invitations,
             class_name: '::BetterTogether::PlatformInvitation',
             foreign_key: :invitable_id

    # For performance - scope to limit invitations in some contexts
    has_many :recent_invitations,
             -> { where(created_at: 30.days.ago..) },
             class_name: '::BetterTogether::PlatformInvitation',
             foreign_key: :invitable_id

    slugged :name

    store_attributes :settings do
      requires_invitation Boolean, default: true
      # Visitors on a secondary domain are sent to the primary domain (SecondaryDomainRedirectMiddleware).
      redirect_secondary_domains Boolean, default: true
      allow_membership_requests Boolean, default: false
      # Master gate for the whole inbound-mail alias surface (community+/agent+/requests+).
      # Defaults true to preserve existing behavior for platforms already relying on it;
      # requests+ is additionally gated by allow_membership_requests via
      # Community#membership_requests_enabled?.
      allow_inbound_mail Boolean, default: true
      # Whether signed-in people may pick their own theme (the colour mode choice is always theirs).
      allow_user_themes Boolean, default: true
      contributors_display_visibility String, default: 'on'
      software_variant String
      network_visibility String, default: 'private'
      connection_bootstrap_state String
      federation_protocol String
      oauth_issuer_url String
      search_query_analytics_enabled Boolean, default: true
      search_query_analytics_mode String, default: 'full'
      # Platform-wide kill switch for custom code snippets.
      snippets_enabled Boolean, default: true
      # Host-wide settlement weather switch, read on the host platform only (see Weather.feature_enabled?).
      weather_enabled Boolean, default: true
    end

    # Alias the database url column to host_url for clarity
    alias_attribute :host_url, :url

    validates :host_url, presence: true, uniqueness: true,
                         format: URI::DEFAULT_PARSER.make_regexp(%w[http https])
    validate :host_url_ssrf_safe
    validates :time_zone,
              presence: true,
              inclusion: {
                in: -> { TZInfo::Timezone.all_identifiers },
                message: '%<value>s is not a valid timezone'
              }
    # Declared explicitly so the class loads while migrations that predate the column run on an empty database.
    attribute :locality, :string, default: 'local'
    enum :locality, { local: 'local', remote: 'remote' }, default: :local, validate: true
    validates :software_variant, inclusion: { in: SOFTWARE_VARIANTS }, allow_blank: true
    validates :network_visibility, inclusion: { in: NETWORK_VISIBILITIES }
    validates :connection_bootstrap_state, inclusion: { in: CONNECTION_BOOTSTRAP_STATES }
    validates :federation_protocol, inclusion: { in: FEDERATION_PROTOCOLS }, allow_blank: true
    validates :search_query_analytics_mode, inclusion: { in: SEARCH_QUERY_ANALYTICS_MODES }
    validates :contributors_display_visibility,
              inclusion: { in: BetterTogether::Authorable::EFFECTIVE_CONTRIBUTOR_DISPLAY_VISIBILITIES }
    validates :oauth_issuer_url, format: URI::DEFAULT_PARSER.make_regexp(%w[http https]), allow_blank: true
    validate :oauth_issuer_url_ssrf_safe
    validate :require_publishing_agreement_for_public_network_visibility

    validate :integration_settings_valid

    after_initialize :set_default_requires_invitation, if: :new_record?
    after_commit :apply_quota_default_limits, on: :update, if: :saved_change_to_quota_default_limits?
    after_update :sync_host_community_privacy, if: -> { host? && saved_change_to_privacy? }
    before_validation :apply_platform_registry_defaults

    # Class method for permitted attributes - used by controllers for strong parameters
    # @return [Array] List of permitted attributes and nested hashes
    def self.permitted_attributes
      [
        :name, :slug, :host_url, :time_zone, :locality, :protected,
        :storage_configuration_id,
        :csp_frame_ancestors_text, :csp_frame_src_text, :csp_img_src_text,
        :csp_script_src_text, :csp_connect_src_text,
        :logo, :remove_logo, :header_banner, :remove_header_banner, :favicon, :remove_favicon, :dark_logo, :remove_dark_logo,
        { theme: BetterTogether::PlatformThemeConfig::KEYS,
          settings: %i[requires_invitation allow_membership_requests allow_user_themes
                       software_variant network_visibility connection_bootstrap_state
                       federation_protocol oauth_issuer_url search_query_analytics_enabled
                       search_query_analytics_mode contributors_display_visibility
                       feature_gate_rollouts],
          quota_default_limits: {} }
      ] + super
    end

    scope :oauth_providers, -> { where(type: 'BetterTogether::OauthPlatform') }

    before_validation :infer_type, on: :create

    has_one_attached :profile_image
    has_one_attached :cover_image
    include PlatformThemeSettings

    # One Sitemap row per locale plus one 'index' row (see BetterTogether::Sitemap).
    has_many :sitemaps, class_name: '::BetterTogether::Sitemap', dependent: :destroy

    has_many :platform_blocks, dependent: :destroy, class_name: 'BetterTogether::Content::PlatformBlock'
    has_many :blocks, through: :platform_blocks
    has_many :platform_snippets, -> { order(:location, :position) },
             class_name: '::BetterTogether::PlatformSnippet', dependent: :destroy
    has_many :platform_snippet_audits, class_name: '::BetterTogether::PlatformSnippetAudit', dependent: :delete_all
    has_many :platform_domains, class_name: '::BetterTogether::PlatformDomain', dependent: :destroy
    has_many :redirects, class_name: '::BetterTogether::Redirect', dependent: :destroy
    has_many :pages, class_name: '::BetterTogether::Page', inverse_of: :platform
    has_many :navigation_areas, class_name: '::BetterTogether::NavigationArea', inverse_of: :platform
    has_many :platform_identity_providers, class_name: '::BetterTogether::PlatformIdentityProvider',
                                           dependent: :destroy
    has_many :platform_trusted_domains, class_name: '::BetterTogether::PlatformTrustedDomain',
                                        dependent: :destroy, inverse_of: :platform
    has_many :trusted_domain_events, class_name: '::BetterTogether::TrustedDomainEvent', dependent: :delete_all
    has_many :operating_platform_associations, class_name: '::BetterTogether::PlatformAssociation',
                                               foreign_key: :operator_platform_id, dependent: :destroy, inverse_of: :operator_platform
    has_many :managed_platform_associations, class_name: '::BetterTogether::PlatformAssociation',
                                             foreign_key: :managed_platform_id, dependent: :destroy, inverse_of: :managed_platform
    has_many :outgoing_platform_connections,
             class_name: '::BetterTogether::PlatformConnection',
             foreign_key: :source_platform_id,
             dependent: :destroy,
             inverse_of: :source_platform
    has_many :incoming_platform_connections,
             class_name: '::BetterTogether::PlatformConnection',
             foreign_key: :target_platform_id,
             dependent: :destroy,
             inverse_of: :target_platform

    after_commit :sync_primary_platform_domain!, on: %i[create update]
    after_commit :reset_mcp_allowed_origins, if: -> { destroyed? || saved_change_to_url? || saved_change_to_locality? }

    # Billing records are reached through their platform, never by a bare class-level
    # read (see docs/billing/platform_isolation.md). Deleting a platform that has
    # billing history is refused rather than silently dropping payment records.
    has_many :billing_default_addresses, class_name: 'BetterTogether::Billing::DefaultAddress', dependent: :restrict_with_error
    has_many :billing_credit_accounts, class_name: 'BetterTogether::Billing::CreditAccount', dependent: :restrict_with_error
    has_many :billing_entitlements, class_name: 'BetterTogether::Billing::Entitlement', dependent: :restrict_with_error
    has_many :billing_events, class_name: 'BetterTogether::Billing::Event', dependent: :restrict_with_error
    has_one :billing_hosted_account, class_name: 'BetterTogether::Billing::HostedAccount', dependent: :restrict_with_error
    has_many :billing_agreement_requirements, class_name: 'BetterTogether::Billing::AgreementRequirement',
                                              dependent: :restrict_with_error
    has_many :billing_notification_receipts, class_name: 'BetterTogether::Billing::NotificationReceipt',
                                             dependent: :restrict_with_error
    has_many :billing_offline_payments, class_name: 'BetterTogether::Billing::OfflinePayment', dependent: :restrict_with_error
    has_many :billing_orders, class_name: 'BetterTogether::Billing::Order', dependent: :restrict_with_error
    has_many :billing_refund_requests, class_name: 'BetterTogether::Billing::RefundRequest', dependent: :restrict_with_error
    has_many :billing_promotions, class_name: 'BetterTogether::Billing::Promotion', dependent: :restrict_with_error
    has_many :billing_subscription_terms, class_name: 'BetterTogether::Billing::SubscriptionTerm', dependent: :restrict_with_error
    has_many :billing_processor_settings, class_name: 'BetterTogether::Billing::ProcessorSetting',
                                          dependent: :restrict_with_error
    has_many :billing_plans, class_name: 'BetterTogether::Billing::Plan', dependent: :restrict_with_error
    has_many :billing_products, class_name: 'BetterTogether::Billing::Product', dependent: :restrict_with_error
    has_many :billing_prices, class_name: 'BetterTogether::Billing::Price', dependent: :restrict_with_error
    has_many :billing_tax_categories, class_name: 'BetterTogether::Billing::TaxCategory', dependent: :restrict_with_error
    has_many :billing_tax_zones, class_name: 'BetterTogether::Billing::TaxZone', dependent: :restrict_with_error
    has_many :billing_tax_rates, class_name: 'BetterTogether::Billing::TaxRate', dependent: :restrict_with_error
    has_many :billing_tax_registrations, class_name: 'BetterTogether::Billing::TaxRegistration', dependent: :restrict_with_error

    # A hosted platform is what hosting-subscription events are about.
    include BetterTogether::Billing::Subjectable

    has_many :storage_configurations,
             class_name: 'BetterTogether::StorageConfiguration',
             dependent: :destroy

    has_many :robots,
             class_name: 'BetterTogether::Robot',
             dependent: :destroy
    has_many :feature_access_grants,
             class_name: 'BetterTogether::FeatureAccessGrant',
             dependent: :destroy
    has_many :quota_grants,
             class_name: 'BetterTogether::QuotaGrant',
             dependent: :destroy

    belongs_to :active_storage_configuration,
               class_name: 'BetterTogether::StorageConfiguration',
               foreign_key: :storage_configuration_id,
               optional: true

    def cache_key
      "#{super}/#{css_block&.updated_at&.to_i}"
    end

    def primary_platform_domain
      return unless self.class.with_connection { |conn| conn.data_source_exists?('better_together_platform_domains') }

      platform_domains.where(primary_flag: true).active.first
    end

    def share_platform_domain
      return unless self.class.with_connection { |conn| conn.data_source_exists?('better_together_platform_domains') }

      platform_domains.share_domain_active.first
    end

    def share_base_url
      share_platform_domain&.url || resolved_host_url
    end

    def resolved_host_url
      primary_platform_domain&.url || host_url
    end

    # Rails url_options (host, protocol, port) for this platform's own address, for building
    # absolute URLs outside a request (rake tasks, jobs, console) without the global APP_HOST.
    def url_options
      uri = URI.parse(resolved_host_url.to_s)
      return {} if uri.host.blank?

      options = { host: uri.host, protocol: uri.scheme }.compact
      options[:port] = uri.port unless uri.port.nil? || [80, 443].include?(uri.port)
      options
    rescue URI::InvalidURIError
      {}
    end

    # Route URL for the platform resource within the current host app.
    # Keep the persisted `url` column available for the platform host URL.
    def route_url(locale: I18n.locale)
      return nil unless persisted?

      BetterTogether::Engine.routes.url_helpers.platform_url(self, locale:)
    end

    def primary_community_extra_attrs
      # bootstrapping_primary_community: true only here, not in the shared
      # PrimaryCommunity concern -- Person also has_community, and its own
      # primary community correctly relies on normal ambient-platform
      # resolution (the "current platform" when a Person signs up IS the
      # right scope for their community). Only a Platform's own primary
      # community needs to self-reference instead -- see
      # PrimaryCommunity#backfill_primary_community_platform, which is
      # itself guarded to is_a?(BetterTogether::Platform) and is the only
      # thing that corrects this flag's platform_id afterward.
      { host:, protected:, bootstrapping_primary_community: true }
    end

    # External platforms (OAuth identity providers like GitHub) always get a
    # private primary community regardless of their own `privacy` value (see
    # PrimaryCommunity#primary_community_privacy) — that community is a
    # structural placeholder, never a real user-facing space. Exempt these
    # platforms from the ceiling check so their own `privacy` (e.g. 'public',
    # used for federation/display purposes) isn't blocked by their
    # intentionally-private placeholder community.
    def privacy_ceiling_exempt?
      remote?
    end

    # A platform is the top of the visibility hierarchy; nothing caps it.
    def self.privacy_ceiling_wrapper_columns
      []
    end

    # The trusted domain that lets this verified email register without an invitation, or nil.
    def trusted_domain_for(email, verified:)
      BetterTogether::PlatformTrustedDomain.match(platform: self, email:, verified:)
    end

    def membership_requests_enabled_for?(community = primary_community)
      allow_membership_requests? && (community&.membership_requests_enabled?(platform: self) || false)
    end

    def feature_gate_rollouts
      raw_rollouts = settings&.fetch('feature_gate_rollouts', {})
      raw_rollouts.is_a?(Hash) ? raw_rollouts.stringify_keys : {}
    end

    def feature_gate_rollouts=(value)
      normalized = value.respond_to?(:to_h) ? value.to_h : value
      sanitized = sanitize_feature_gate_rollouts(normalized)
      self.settings = settings.merge('feature_gate_rollouts' => sanitized)
    end

    # What the steward chose for billing currencies: { 'enabled' => ['CAD'], 'primary' => 'CAD' }. Blank means not chosen yet
    # (see Billing::Configuration.enabled_currencies for what applies then).
    def billing_currency_settings
      raw = settings&.fetch('billing_currencies', {})
      raw.is_a?(Hash) ? raw.stringify_keys : {}
    end

    def billing_currency_settings=(value)
      self.settings = settings.merge('billing_currencies' => value.to_h.stringify_keys.slice('enabled', 'primary'))
    end

    # Per-platform override of the initial quota limits, { 'media_storage' =>
    # { 'person' => bytes, ... } }. Blank/absent means "inherit" (see Quotas::Defaults).
    def quota_default_limits
      raw = settings&.fetch('quota_default_limits', {})
      raw.is_a?(Hash) ? raw.deep_stringify_keys : {}
    end

    def quota_default_limits=(value)
      normalized = value.respond_to?(:to_unsafe_h) ? value.to_unsafe_h : value
      self.settings = settings.merge('quota_default_limits' => BetterTogether::Quotas::Defaults.sanitize_overrides(normalized))
    end

    # Values for settings declared through BetterTogether.register_platform_setting, as
    # { 'group' => { 'field' => value } }. Unregistered keys are never stored.
    def integration_settings
      raw = settings&.fetch('integrations', {})
      raw.is_a?(Hash) ? raw.deep_stringify_keys : {}
    end

    def integration_settings=(value)
      incoming = value.respond_to?(:to_unsafe_h) ? value.to_unsafe_h : value.to_h
      merged = integration_settings
      incoming.each do |group, fields|
        next unless fields.respond_to?(:each_pair)

        fields.each_pair { |field, raw| assign_integration_value(merged, "#{group}.#{field}", raw) }
      end
      self.settings = settings.merge('integrations' => merged)
    end

    # The effective value: the stored one, else the host-only environment fallback, else the default.
    def integration_setting(key)
      definition = BetterTogether::PlatformSettingsRegistry.find(key)
      return unless definition

      stored = integration_settings.dig(definition.group, definition.field)
      return stored unless stored.nil? || stored == ''

      env_value = integration_setting_env_value(definition)
      env_value.nil? ? definition.default : env_value
    end

    # :platform, :env or :default, so the form can say where the value comes from.
    def integration_setting_source(key)
      definition = BetterTogether::PlatformSettingsRegistry.find(key)
      return :default unless definition

      stored = integration_settings.dig(definition.group, definition.field)
      return :platform unless stored.nil? || stored == ''

      integration_setting_env_value(definition).nil? ? :default : :env
    end

    def feature_rollout_for(feature_key)
      registry_entry = BetterTogether::FeatureRegistry.find(feature_key)
      return 'off' unless registry_entry

      feature_gate_rollouts.fetch(
        feature_key.to_s,
        registry_entry.fetch(:default_rollout)
      )
    end

    def to_s
      name
    end

    # People holding an active steward role on this platform.
    def steward_person_ids
      person_platform_memberships.current.joins(:role)
                                 .where(better_together_roles: { identifier: 'platform_steward' })
                                 .distinct.pluck(:member_id)
    end

    def steward?(person)
      person.present? && steward_person_ids.include?(person.id)
    end

    # True when deleting this person would leave the platform without a steward.
    def last_steward?(person)
      ids = steward_person_ids
      ids.size == 1 && ids.first == person&.id
    end

    # One row is one platform whichever subtype it was loaded or built as; AR's own check requires the same class.
    def ==(other)
      super || (other.is_a?(BetterTogether::Platform) && !id.nil? && other.id == id)
    end
    alias eql? ==

    private

    # A platform's privacy is not capped by its own primary community: that community follows the
    # platform (see sync_host_community_privacy), so letting it cap the platform would lock a private
    # platform out of ever becoming public again.
    def wrapping_privacy_ceiling_community
      nil
    end

    # The host community is the platform's own face (name, logo, cover), so it always carries the
    # platform's privacy. Other communities set their privacy independently. update_columns: the platform's
    # visibility was just validated, and the community's own ceiling check would be circular.
    def sync_host_community_privacy
      return if community.blank? || community.privacy == privacy

      community.update_columns(privacy:, updated_at: Time.current)
    end

    def reset_mcp_allowed_origins
      BetterTogether::Mcp::AllowedOrigins.reset_cache!
    end

    def set_default_requires_invitation
      self.requires_invitation = true if requires_invitation.nil?
    end

    def host_url_ssrf_safe
      BetterTogether::SafeFederationUrlValidator
        .new(attributes: [:host_url])
        .validate_each(self, :host_url, host_url)
    end

    def assign_integration_value(target, key, raw)
      definition = BetterTogether::PlatformSettingsRegistry.find(key)
      return unless definition
      # A blank secret field means "keep the stored secret".
      return if definition.secret && raw.blank?

      target[definition.group] = (target[definition.group] || {}).merge(definition.field => definition.cast(raw))
    end

    def integration_setting_env_value(definition)
      return unless host? && definition.env_fallback.present?

      ENV[definition.env_fallback].presence
    end

    def integration_settings_valid
      integration_settings.each do |group, fields|
        fields.each do |field, value|
          definition = BetterTogether::PlatformSettingsRegistry.find("#{group}.#{field}")
          message = definition&.error_for(value)
          errors.add(:integration_settings, "#{definition.label || definition.key}: #{message}") if message
        end
      end
    end

    def oauth_issuer_url_ssrf_safe
      return if oauth_issuer_url.blank?

      BetterTogether::SafeFederationUrlValidator
        .new(attributes: [:oauth_issuer_url])
        .validate_each(self, :oauth_issuer_url, oauth_issuer_url)
    end

    def require_publishing_agreement_for_public_network_visibility
      return unless network_visibility == 'public'
      return unless new_record? || will_save_change_to_network_visibility?

      BetterTogether::PublicVisibilityGate.allow!(
        record: self,
        actor: Current.agent,
        target_network_visibility: network_visibility
      )
    end

    def saved_change_to_quota_default_limits?
      before, after = saved_change_to_settings
      (before || {})['quota_default_limits'] != (after || {})['quota_default_limits']
    end

    def apply_quota_default_limits
      return unless local_hosted?

      BetterTogether::Quotas::ApplyPlatformDefaultsJob.perform_later(id)
    end

    def sanitize_feature_gate_rollouts(value)
      return {} unless value.is_a?(Hash)

      allowed_keys = BetterTogether::FeatureRegistry.keys
      allowed_rollouts = BetterTogether::FeatureRegistry::VALID_ROLLOUTS

      value.each_with_object({}) do |(key, rollout), sanitized|
        next unless allowed_keys.include?(key.to_s)
        next unless allowed_rollouts.include?(rollout.to_s)

        sanitized[key.to_s] = rollout.to_s
      end
    end

    # Safety net for code that builds a plain Platform: the subtype follows the host and locality.
    # Creation sites that know their type build the subclass directly.
    def infer_type
      return if type.present?

      self.type = (if host? then 'BetterTogether::OperatorPlatform'
                   elsif remote?
                     OauthPlatform.provider_identifier?(identifier) ? 'BetterTogether::OauthPlatform' : 'BetterTogether::FederatedPlatform'
                   else 'BetterTogether::HostedPlatform'
                   end)
    end
  end
end
