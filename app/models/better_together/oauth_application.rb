# frozen_string_literal: true

module BetterTogether
  # OAuth2 application registration for API and MCP access.
  # Each n8n workflow, management tool instance, or bot gets its own
  # application with scoped permissions.
  #
  # Supports both client_credentials (machine-to-machine) and
  # authorization_code (user-delegated) grant flows.
  class OauthApplication < PlatformRecord
    include ::Doorkeeper::Orm::ActiveRecord::Mixins::Application

    self.table_name = 'better_together_oauth_applications'

    belongs_to :owner,
               class_name: 'BetterTogether::Person',
               optional: true,
               inverse_of: :oauth_applications
    belongs_to :platform,
               class_name: 'BetterTogether::Platform',
               optional: true
    belongs_to :robot, class_name: 'BetterTogether::Robot', optional: true
    belongs_to :community, class_name: 'BetterTogether::Community', optional: true

    scope :for_platform, ->(platform) { where(platform: platform) }

    validates :name, presence: true
    validate :validate_scopes_for_owner
    validate :community_must_exist
    validate :agent_credential_bound_to_platform
    validate :identity_scopes_need_platform_manager
    validate :sign_in_community_on_this_platform

    TRUSTED_ONLY_SCOPES = %w[admin mcp_access].freeze
    # Scopes that let a client learn who a person is.
    IDENTITY_SCOPES = %w[openid email profile].freeze

    # Trusted only when the application belongs to the host platform and is owned by a manager of it.
    # A trusted app skips the consent screen unless it asks for an identity scope.
    # @return [Boolean]
    def trusted?
      !!(platform&.host? && owner&.platform_manager?(platform))
    end

    # A token is only valid on the platform its application was registered for.
    # Legacy applications without a platform are treated as host platform only.
    def usable_on?(request_platform)
      return false if request_platform.blank?

      (platform || BetterTogether::Platform.find_by(host: true))&.id == request_platform.id
    end

    # The platform whose issuer and keys answer for this client.
    def issuing_platform
      platform || BetterTogether::Platform.find_by(host: true)
    end

    # An agent credential authenticates as a Robot instead of its owner.
    # @return [Boolean]
    def agent?
      robot_id.present?
    end

    # Doorkeeper reads an empty list as every configured scope, so fall back to the default ones,
    # for new applications and for rows already saved without any.
    def scopes
      super.presence || ::Doorkeeper.config.default_scopes
    end

    # List of all available OAuth scopes for documentation
    # @return [Array<String>]
    def self.available_scopes
      Doorkeeper.config.scopes.to_a
    end

    def untrusted_scopes
      scopes.to_a & TRUSTED_ONLY_SCOPES
    end

    # Permitted attributes for strong parameters
    # @return [Array<Symbol>]
    def self.permitted_attributes(id: false, destroy: false)
      attrs = %i[name redirect_uri scopes confidential]
      attrs << :id if id
      attrs << :_destroy if destroy
      attrs
    end

    private

    # A value that is not a community must be refused: the column would read it as "no limit".
    def community_must_exist
      return if [nil, ''].include?(community_id_before_type_cast)
      return if community_id.present? && (!will_save_change_to_community_id? || BetterTogether::Community.exists?(community_id))

      errors.add(:community, :invalid)
    end

    # Anything that changes who is signed in or where the code goes. Renaming must still work after the owner's role ends.
    def approval_changing?
      new_record? ||
        changed.intersect?(%w[scopes owner_id owner_type platform_id robot_id confidential community_id]) ||
        redirect_uri.to_s.split != redirect_uri_in_database.to_s.split ||
        post_logout_redirect_uris != post_logout_redirect_uris_in_database.to_s.split
    end

    def sign_in_community_on_this_platform
      return if community_id.blank? || !scopes.to_a.intersect?(IDENTITY_SCOPES) || community_here?

      errors.add(:community, :not_on_this_platform)
    end

    def community_here?
      here = issuing_platform
      return false unless community && here

      community.platform_id == here.id || community_id == here.community_id
    end

    # Only a platform manager registers a client that signs people in, and never for a robot.
    def identity_scopes_need_platform_manager
      return unless scopes.to_a.intersect?(IDENTITY_SCOPES) && approval_changing?
      return if !agent? && manager_approved?

      errors.add(:scopes, :identity_needs_manager)
    end

    # The owner registered it as a manager, or a manager is editing it now, whoever registered it.
    def manager_approved?
      owner&.platform_manager?(platform || ::Current.platform) || edited_by_manager?
    end

    def edited_by_manager?
      !new_record? && ::Current.person&.platform_manager?(platform || ::Current.platform)
    end

    def agent_credential_bound_to_platform
      return unless agent? && platform_id.blank?

      errors.add(:platform, 'is required for agent credentials')
    end

    def validate_scopes_for_owner
      return if trusted? || owner&.platform_manager?(platform || Current.platform)

      invalid_scopes = untrusted_scopes
      return if invalid_scopes.empty?

      errors.add(:scopes, "cannot include: #{invalid_scopes.join(', ')}")
    end
  end
end
