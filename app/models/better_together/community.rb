# frozen_string_literal: true

require 'storext'

module BetterTogether
  # A gathering
  class Community < PlatformRecord # rubocop:todo Metrics/ClassLength
    include Base64ImageInput
    include Contactable
    include ContactData
    include Geography::Locatable::AddressData
    include HostsEvents
    include Identifier
    include Infrastructure::BuildingConnections
    include Invitable
    include Joinable
    include Permissible
    include PlatformHost
    include Protected
    include Privacy
    include Metrics::Shareable
    include Metrics::Viewable
    include Quotas::Owner
    include Reportable
    include Searchable
    include Shortlinkable
    include SitemapRefreshable
    include ::Storext.model
    include Geography::Locatable::LocationMapPoints

    belongs_to :creator,
               class_name: '::BetterTogether::Person',
               optional: true,
               inverse_of: :created_communities
    has_one :primary_platform,
            class_name: '::BetterTogether::Platform',
            foreign_key: :community_id,
            inverse_of: :community,
            dependent: :nullify

    # Transient (non-persisted) flag: set by PrimaryCommunity#create_primary_community
    # when this Community is being created as some Platform's own primary
    # community, so it doesn't try to resolve the generic ambient platform
    # (Current.platform / host platform / Platform.first) for a platform_id
    # that PrimaryCommunity#backfill_primary_community_platform is going to
    # overwrite anyway once the owning platform has a persisted id. Without
    # this, any platform after the very first ends up with its own primary
    # community silently scoped under whatever the ambient platform happens
    # to be (typically the host platform) instead of itself — which as of
    # PrivacyCeilingValidatable actively breaks community creation whenever
    # that ambient platform is more restrictive than the community being
    # bootstrapped.
    attr_accessor :bootstrapping_primary_community

    # The very first Platform ever created has no platform yet for its own host
    # community to reference — PrimaryCommunity#create_primary_community creates
    # this community first (better_together_communities.platform_id is
    # nullable), then Platform saves referencing it (community_id is NOT NULL,
    # so Platform must reference an already-persisted community), then
    # backfill_primary_community_platform sets this platform_id once the
    # platform itself has a persisted id. Overrides
    # PlatformScoped#platform_presence_optional? — see that concern for why
    # this is a hook method rather than a redeclared belongs_to.
    def platform_presence_optional?
      bootstrapping_host_community? || bootstrapping_primary_community
    end

    def bootstrapping_host_community?
      host? && !BetterTogether::Platform.exists?(host: true)
    end

    has_many :governing_bodies, class_name: 'BetterTogether::GoverningBody', foreign_key: :governed_community_id,
                                inverse_of: :governed_community, dependent: :nullify
    has_many :calendars, class_name: 'BetterTogether::Calendar', dependent: :destroy
    has_one :default_calendar, -> { where(name: 'Default') }, class_name: 'BetterTogether::Calendar'
    has_many :pages, class_name: 'BetterTogether::Page', dependent: :nullify
    has_many :posts, class_name: 'BetterTogether::Post', dependent: :nullify

    store_attributes :settings do
      contributors_display_visibility String, default: 'inherit'
    end

    # Community invitations
    has_many :invitations, -> { where(invitable_type: 'BetterTogether::Community') },
             as: :invitable,
             class_name: 'BetterTogether::CommunityInvitation',
             dependent: :destroy

    # Roles a membership here can hold: this platform's community roles and those of this community's own subtype.
    def assignable_roles
      types = BetterTogether::Membership.role_resource_types('BetterTogether::Community') &
              self.class.ancestors.map(&:name)

      BetterTogether::Role.for_platform(platform || Current.platform).where(resource_type: types)
    end

    joinable joinable_type: 'community',
             member_type: 'person',
             dependent: :destroy

    slugged :name, slug_uniqueness: false

    translates :name, type: :string
    translates :description, backend: :action_text

    searchable pg_search: {
      against: [:identifier],
      using: {
        tsearch: {
          prefix: true,
          dictionary: 'simple'
        }
      }
    }

    # The community's own place. A plain association, not Locatable::One (which also makes a record Mappable).
    has_one :location, class_name: 'BetterTogether::Geography::LocatableLocation', as: :locatable,
                       dependent: :destroy, autosave: true

    # Adds the located_in(place) scope (settlement pages list the communities located in them) without making the
    # community Mappable; it works off the has_one :location above.
    include Geography::Locatable::LocatedIn

    accepts_base64_image :logo_data, attachment: :logo, filename_field: :logo_filename, default_name: 'logo'
    accepts_base64_image :cover_image_data, attachment: :cover_image, filename_field: :cover_image_filename,
                                            default_name: 'cover'
    accepts_base64_image :profile_image_data, attachment: :profile_image, filename_field: :profile_image_filename,
                                              default_name: 'profile'

    has_one_attached :profile_image do |attachable|
      attachable.variant :optimized_jpeg, resize_to_limit: [200, 200],
                                          # rubocop:todo Layout/LineLength
                                          saver: { strip: true, quality: 90, interlace: true, optimize_coding: true, trellis_quant: true, quant_table: 3 },
                                          format: 'jpg',
                                          preprocessed: true
      # rubocop:enable Layout/LineLength
      attachable.variant :optimized_png, resize_to_limit: [200, 200],
                                         saver: { strip: true, quality: 90, optimize_coding: true },
                                         format: 'png',
                                         preprocessed: true
    end

    has_one_attached :cover_image do |attachable|
      attachable.variant :optimized_jpeg, resize_to_limit: [2400, 600],
                                          # rubocop:todo Layout/LineLength
                                          saver: { strip: true, quality: 90, interlace: true, optimize_coding: true, trellis_quant: true, quant_table: 3 },
                                          format: 'jpg',
                                          preprocessed: true
      # rubocop:enable Layout/LineLength
      attachable.variant :optimized_png, resize_to_limit: [2400, 600],
                                         saver: { strip: true, quality: 90, optimize_coding: true },
                                         format: 'png',
                                         preprocessed: true
    end

    alias card_image cover_image

    has_one_attached :logo do |attachable|
      attachable.variant :optimized_jpeg, resize_to_limit: [200, 200],
                                          # rubocop:todo Layout/LineLength
                                          saver: { strip: true, quality: 90, interlace: true, optimize_coding: true, trellis_quant: true, quant_table: 3 },
                                          format: 'jpg',
                                          preprocessed: true
      # rubocop:enable Layout/LineLength
      attachable.variant :optimized_png, resize_to_limit: [200, 200],
                                         saver: { strip: true, quality: 90, optimize_coding: true },
                                         format: 'png',
                                         preprocessed: true
    end

    # Virtual attributes to track removal
    attr_accessor :remove_profile_image, :remove_cover_image, :remove_logo

    # Callbacks to remove images if necessary
    before_save :purge_profile_image, if: -> { remove_profile_image == '1' }
    before_save :purge_cover_image, if: -> { remove_cover_image == '1' }
    before_save :purge_logo, if: -> { remove_logo == '1' }
    after_create :create_default_calendar
    after_create :grant_creator_organizer_membership
    after_commit :clear_host_community_cache, if: -> { saved_change_to_attribute?(:host) }

    validates :name, presence: true
    validate :host_privacy_matches_platform, if: -> { host? && persisted? && will_save_change_to_privacy? }
    validates :contributors_display_visibility,
              inclusion: { in: BetterTogether::Authorable::CONTRIBUTOR_DISPLAY_VISIBILITIES }

    def self.extra_permitted_attributes
      super + %i[requires_invitation allow_membership_requests contributors_display_visibility]
    end

    # Communities that stand behind a BackgroundCommunityOwner record. A host or platform community is never one,
    # even if a record points at it.
    def self.background
      owned = owned_by_background_owners
      return BetterTogether::Community.unscoped.none unless owned

      owned.where(host: [false, nil])
           .where.not(id: BetterTogether::Platform.unscoped.where.not(community_id: nil).select(:community_id))
    end

    def self.owned_by_background_owners
      base = BetterTogether::Community.unscoped
      relations = BetterTogether::BackgroundCommunityOwner.included_in_models.map do |owner|
        base.where(id: owner.unscoped.where.not(community_id: nil).select(:community_id))
      end
      relations.reduce(:or)
    end
    private_class_method :owned_by_background_owners

    # For every list, picker and directory of communities. Access checks must not use it.
    def self.foreground
      where.not(id: background.select(:id))
    end

    def background?
      persisted? && self.class.background.exists?(id)
    end

    # Nobody joins a background community by themselves.
    def supports_self_service_membership?
      super && !background?
    end

    # Communities the sitemap indexes for a platform. Host apps narrow this to keep communities out of it.
    def self.sitemap_listable(platform)
      for_platform(platform).privacy_public.within_privacy_ceiling.foreground
    end

    def self.host_community
      @host_community ||= find_by(host: true)
    end

    def self.reset_host_community_cache!
      @host_community = nil
    end

    def as_community
      becomes(self.class.base_class)
    end

    def clear_host_community_cache
      self.class.reset_host_community_cache!
    end

    def membership_requests_enabled?(platform: primary_platform || ::BetterTogether::Platform.find_by(host: true))
      ActiveModel::Type::Boolean.new.cast(self[:allow_membership_requests]) &&
        ActiveModel::Type::Boolean.new.cast(platform&.allow_membership_requests?) &&
        !background?
    end

    # Resize the cover image to specific dimensions
    def cover_image_variant(width, height)
      cover_image.variant(resize_to_fill: [width, height])
    end

    def optimized_cover_image
      if cover_image.content_type == 'image/svg+xml'
        cover_image
      elsif cover_image.content_type == 'image/png'
        cover_image.variant(:optimized_png)
      else
        cover_image.variant(:optimized_jpeg)
      end
    end

    alias optimized_card_image optimized_cover_image

    def optimized_logo
      if logo.content_type == 'image/svg+xml'
        # If SVG, return the original without transformation
        logo

      # For other formats, analyze to determine transparency
      elsif logo.content_type == 'image/png'
        # If PNG with transparency, return the optimized PNG variant
        logo.variant(:optimized_png)
      else
        # Otherwise, use the optimized JPG variant
        logo.variant(:optimized_jpeg)
      end
    end

    def optimized_profile_image
      if profile_image.content_type == 'image/svg+xml'
        # If SVG, return the original without transformation
        profile_image

      # For other formats, analyze to determine transparency
      elsif profile_image.content_type == 'image/png'
        # If PNG with transparency, return the optimized PNG variant
        profile_image.variant(:optimized_png)
      else
        # Otherwise, use the optimized JPG variant
        profile_image.variant(:optimized_jpeg)
      end
    end

    def to_s
      name
    end

    # Override invitation additional exclusions to exclude existing members
    def self.invitation_additional_exclusions(community_instance, invited_ids)
      existing_member_ids = community_instance.person_community_memberships.pluck(:member_id)
      (invited_ids + existing_member_ids).uniq
    end

    def short_link_target_url
      BetterTogether::Engine.routes.url_helpers.community_url(self, locale: I18n.locale)
    end

    private

    # The host community follows its platform's privacy; change the platform's privacy instead.
    def host_privacy_matches_platform
      platform = ::BetterTogether::Platform.find_by(host: true, community_id: id)
      return if platform.nil? || platform.privacy == privacy

      errors.add(:privacy, :host_community_follows_platform,
                 message: "must match the host platform privacy ('#{platform.privacy}')")
    end

    # The creator holds an explicit, visible Organizer membership, so access follows the role and can be
    # handed off or revoked like anyone else's. Idempotent; skipped when the role set is not seeded yet.
    def grant_creator_organizer_membership
      return if creator.blank?

      role = Role.find_default('community_organizer', platform: platform)
      return if role.blank?

      person_community_memberships.find_or_create_by!(member: creator, role:) do |membership|
        membership.status = 'active'
        membership.skip_notifications = true
      end
    end

    def create_default_calendar
      calendar_identifier = "default-#{identifier}"
      calendar = build_default_calendar(calendar_identifier)
      calendar.save! if calendar.new_record? || calendar.changed?
    rescue ActiveRecord::RecordInvalid => e
      log_default_calendar_seed_error(e.record, calendar_identifier)
      raise
    end

    def build_default_calendar(calendar_identifier)
      calendars.find_or_initialize_by(identifier: calendar_identifier).tap do |calendar|
        # Same platform as the community, so its identifier is unique per platform; the slug
        # is deterministic rather than the shared "default" slug.
        calendar.platform_id ||= platform_id
        calendar.slug = calendar_identifier if calendar.slug.blank?
        calendar.name = 'Default' if calendar.name.blank?
        calendar.description = I18n.t(
          'better_together.calendars.default_description',
          community_name: name,
          default: 'Default calendar for %<community_name>s'
        )
      end
    end

    def log_default_calendar_seed_error(record, calendar_identifier)
      Rails.logger.error(
        '[BetterTogether::Community#create_default_calendar] ' \
        "community_id=#{id} identifier=#{identifier} " \
        "calendar_identifier=#{calendar_identifier} errors=#{record.errors.full_messages.join(' | ')} " \
        "attrs=#{record.attributes.slice('id', 'community_id', 'identifier', 'locale', 'privacy', 'protected').inspect} " \
        "slug=#{record.try(:slug).inspect} name=#{record.try(:name).inspect}"
      )
    end

    include ::BetterTogether::RemoveableAttachment
  end
end
