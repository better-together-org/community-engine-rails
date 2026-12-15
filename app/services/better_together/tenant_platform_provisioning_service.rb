# frozen_string_literal: true

module BetterTogether
  # Provisions a new tenant Platform end-to-end in a single transaction.
  #
  # Model callbacks on Platform handle:
  #   - primary PlatformDomain (sync_primary_platform_domain! after_commit)
  #   - primary Community (create_primary_community before_validation)
  #   - federation registry defaults (apply_platform_registry_defaults before_validation)
  #
  # This service adds:
  #   - Optional admin User + PersonPlatformMembership (platform_steward)
  #   - Optional admin PersonCommunityMembership (community_governance_council)
  #   - Transactional wrapper so partial failures roll back completely
  #
  # Idempotent: uses find_or_initialize_by(host_url:) — safe to re-run.
  #
  # Usage:
  #   result = BetterTogether::TenantPlatformProvisioningService.call(
  #     name: 'My Tenant',
  #     host_url: 'https://tenant.example.com',
  #     time_zone: 'America/Toronto',
  #     admin: { email: 'admin@example.com', password: 'SecurePass1!' }
  #   )
  #   result.success? # => true
  #   result.platform # => BetterTogether::Platform instance
  class TenantPlatformProvisioningService # rubocop:todo Metrics/ClassLength
    Result = Struct.new(
      :platform,
      :community,
      :domain,
      :admin_user,
      :errors
    ) do
      def success?
        errors.blank?
      end
    end

    def self.call(**)
      new(**).call
    end

    # Attaches an already-built (and already-form-validated) User as steward of an
    # existing platform, granting the same platform_steward + community_governance_council
    # roles #provision_admin! grants during full provisioning. Used by
    # NewPlatformSetupStepsController#create_steward_account, where the platform was
    # already created by an earlier wizard step and the steward User is built via
    # NewPlatformStewardForm rather than the flat admin: hash #call accepts - the two
    # callers construct/validate their User differently, but converge here on the same
    # idempotent role-assignment path #provision_admin! uses internally.
    def self.provision_steward_for_existing_platform!(platform:, user:)
      ActiveRecord::Base.transaction do
        place_account_on_platform(user, platform)
        user.save!
        assign_platform_role!(platform, user.person)
        assign_community_role!(platform, user.person)
        ensure_navigation!(platform)

        primary_community = platform.primary_community
        if primary_community && primary_community.creator.nil?
          primary_community.update!(creator: user.person)
        end
      end
      user
    end

    # Accounts are per platform. Without this the user and person fall back to the platform serving
    # the request (the operator's), and the steward cannot sign in on the new platform's own domain.
    def self.place_account_on_platform(user, platform)
      user.build_person unless user.person
      user.platform = platform
      user.person.platform = platform
    end

    def self.assign_platform_role!(platform, person)
      role = platform_steward_role(platform)
      return unless role

      membership = platform.person_platform_memberships.find_or_create_by!(member: person, role:) { |record| record.status = 'active' }
      membership.activate! if membership.pending?
      membership
    end

    def self.assign_community_role!(platform, person)
      community = platform.primary_community
      role = community_governance_role(platform)
      return unless community && role

      membership = community.person_community_memberships.find_or_create_by!(member: person, role:) { |record| record.status = 'active' }
      membership.activate! if membership.pending?
      membership
    end

    def self.platform_steward_role(platform)
      ensure_default_roles!(platform)
      ::BetterTogether::Role.find_default('platform_steward', platform:) ||
        ::BetterTogether::Role.find_default('platform_manager', platform:)
    end

    def self.community_governance_role(platform)
      ensure_default_roles!(platform)
      ::BetterTogether::Role.find_default('community_governance_council', platform:)
    end

    # Every platform owns its own copy of the default roles and permissions.
    def self.ensure_default_roles!(platform)
      return if ::BetterTogether::Role.for_platform(platform).exists?

      ::BetterTogether::AccessControlBuilder.seed_data(platform:)
    end

    # A hosted platform owns its navigation from the start. Without its own areas it would fall back to the
    # host platform's menu (NavigationItemsHelper#navigation_area_for). Seeded once, from the same builder
    # the host uses, so the steward's header, footer and admin menu are theirs to edit.
    def self.ensure_navigation!(platform)
      return if platform.host? || platform.navigation_areas.exists?

      # Seeding is a system write: without this, the signed-in operator running the wizard is the acting
      # agent and the publishing-agreement gate rejects the seeded public pages.
      ::BetterTogether::PublicVisibilityGate.as_system { ::BetterTogether::NavigationBuilder.seed_data(platform:) }
    end

    def initialize(name:, host_url:, time_zone: 'UTC', host: false, admin: nil)
      @name      = name
      @host_url  = host_url
      @time_zone = time_zone
      @host      = host
      @admin     = admin
    end

    def call # rubocop:disable Metrics/AbcSize
      result = nil
      ActiveRecord::Base.transaction { result = build_result! }
      # after_commit has now fired (sync_primary_platform_domain!); reload to pick up the domain
      result.platform&.reload
      Result.new(
        platform: result.platform,
        community: result.platform&.primary_community,
        domain: result.platform&.primary_platform_domain,
        admin_user: result.admin_user,
        errors: []
      )
    rescue ActiveRecord::RecordInvalid => e
      failure_result(e.record.errors.full_messages)
    rescue StandardError => e
      failure_result([e.message])
    end

    private

    def build_result!
      platform   = provision_platform!
      admin_user = provision_admin!(platform) if @admin.present?

      Result.new(
        platform:,
        community: platform.primary_community,
        domain: platform.primary_platform_domain,
        admin_user:,
        errors: []
      )
    end

    def failure_result(errors)
      Result.new(platform: nil, community: nil, domain: nil, admin_user: nil, errors:)
    end

    def provision_platform!
      platform = ::BetterTogether::Platform.find_by(host_url: @host_url) ||
                 (@host ? ::BetterTogether::OperatorPlatform : ::BetterTogether::HostedPlatform).new(host_url: @host_url)

      platform.assign_attributes(
        name: @name,
        time_zone: @time_zone,
        locality: 'local',
        host: @host,
        privacy: 'public'
      )

      platform.save!
      self.class.ensure_default_roles!(platform)
      self.class.ensure_navigation!(platform)
      platform
    end

    def provision_admin!(platform) # rubocop:todo Metrics/AbcSize
      user = ::BetterTogether::User.find_or_initialize_by(email: @admin[:email], platform_id: platform.id)
      user.build_person unless user.person

      user.assign_attributes(@admin.except(:name))
      user.person.name = @admin[:name] if @admin[:name].present?
      self.class.place_account_on_platform(user, platform)
      user.save!

      self.class.assign_platform_role!(platform, user.person)
      self.class.assign_community_role!(platform, user.person)

      user
    end
  end
end
