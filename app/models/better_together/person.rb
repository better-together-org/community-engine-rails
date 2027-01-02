# frozen_string_literal: true

require 'storext'

module BetterTogether
  # A human being
  class Person < PlatformRecord # rubocop:todo Metrics/ClassLength
    def self.primary_community_delegation_attrs
      []
    end

    include Author
    include BackgroundCommunityOwner
    include Communicator
    include Contactable
    include CreatedRecords
    include FriendlySlug
    include GovernanceParticipant
    include Agentic
    include HostsEvents
    include Identifier
    include Identity
    include InvitationParticipant
    include Member
    include PrimaryCommunity
    include Privacy
    include Quotas::Owner
    include Reportable
    include Seedable
    include TimezoneAttributeAliasing
    include Viewable
    include Metrics::Viewable
    include ::Storext.model

    has_community

    # Set up membership associations for platforms and communities
    member joinable_type: 'platform', member_type: 'person', dependent: :destroy
    member joinable_type: 'community', member_type: 'person', dependent: :destroy

    # Membership history is about the person, so it goes with them; events they only acted on keep their row.
    has_many :membership_events, foreign_key: :member_id, class_name: 'BetterTogether::MembershipEvent',
                                 inverse_of: :member, dependent: :delete_all
    has_many :acted_membership_events, foreign_key: :actor_id, class_name: 'BetterTogether::MembershipEvent',
                                       inverse_of: :actor, dependent: :nullify

    has_many :conversation_participants, dependent: :destroy
    has_many :conversations, through: :conversation_participants
    has_many :created_conversations,
             foreign_key: :creator_id,
             class_name: 'BetterTogether::Conversation',
             dependent: :destroy,
             inverse_of: :creator

    has_many :agreement_participants, as: :participant, class_name: 'BetterTogether::AgreementParticipant', dependent: :destroy
    has_many :agreements, through: :agreement_participants

    has_many :person_blocks, foreign_key: :blocker_id, dependent: :destroy, class_name: 'BetterTogether::PersonBlock'
    has_many :blocked_people, through: :person_blocks, source: :blocked
    has_many :blocked_by_person_blocks, foreign_key: :blocked_id, dependent: :destroy, class_name: 'BetterTogether::PersonBlock'
    has_many :blockers, through: :blocked_by_person_blocks, source: :blocker

    # Ids of people this person has blocked or who have blocked them.
    # The platform this person's account belongs to (accounts are per platform).
    def account_platform
      BetterTogether::Platform.find_by(id: platform_id)
    end

    # True when removing this person would leave their platform without a steward.
    def last_platform_steward?
      account_platform&.last_steward?(self) || false
    end

    def block_related_person_ids
      person_blocks.pluck(:blocked_id) | blocked_by_person_blocks.pluck(:blocker_id)
    end

    # True when either person has blocked the other.
    def block_between?(other)
      other.present? && block_related_person_ids.include?(other.id)
    end

    has_many :reports_made, foreign_key: :reporter_id, class_name: 'BetterTogether::Report', dependent: :destroy
    # Overrides Reportable's default (no dependent:) to preserve this model's pre-existing
    # cascade-delete behavior for reports filed against a person.
    has_many :reports_received, as: :reportable, class_name: 'BetterTogether::Report', dependent: :destroy

    # Metrics reports created by this person
    has_many :user_account_reports, foreign_key: :creator_id, class_name: 'BetterTogether::Metrics::UserAccountReport', dependent: :destroy,
                                    inverse_of: :creator
    has_many :link_checker_reports, foreign_key: :creator_id, class_name: 'BetterTogether::Metrics::LinkCheckerReport', dependent: :destroy,
                                    inverse_of: :creator
    has_many :page_view_reports, foreign_key: :creator_id, class_name: 'BetterTogether::Metrics::PageViewReport', dependent: :destroy,
                                 inverse_of: :creator
    has_many :link_click_reports, foreign_key: :creator_id, class_name: 'BetterTogether::Metrics::LinkClickReport', dependent: :destroy,
                                  inverse_of: :creator

    has_many :notifications, as: :recipient, dependent: :destroy, class_name: 'Noticed::Notification'
    has_many :notification_mentions, as: :record, dependent: :destroy, class_name: 'Noticed::Event'

    has_many :person_platform_integrations, dependent: :destroy

    has_many :source_person_links, foreign_key: :source_person_id, dependent: :destroy,
                                   class_name: 'BetterTogether::PersonLink', inverse_of: :source_person
    has_many :target_person_links, foreign_key: :target_person_id, dependent: :destroy,
                                   class_name: 'BetterTogether::PersonLink', inverse_of: :target_person
    has_many :granted_person_access_grants, foreign_key: :grantor_person_id, dependent: :destroy,
                                            class_name: 'BetterTogether::PersonAccessGrant', inverse_of: :grantor_person
    has_many :received_person_access_grants, foreign_key: :grantee_person_id, dependent: :destroy,
                                             class_name: 'BetterTogether::PersonAccessGrant', inverse_of: :grantee_person
    has_many :feature_access_grants,
             class_name: 'BetterTogether::FeatureAccessGrant',
             dependent: :destroy,
             inverse_of: :person
    has_many :granted_feature_access_grants,
             foreign_key: :granted_by_person_id,
             class_name: 'BetterTogether::FeatureAccessGrant',
             dependent: :nullify,
             inverse_of: :granted_by_person
    has_many :person_linked_seeds, foreign_key: :recipient_person_id, dependent: :destroy,
                                   class_name: 'BetterTogether::PersonLinkedSeed', inverse_of: :recipient_person
    has_many :webhook_endpoints,
             class_name: 'BetterTogether::WebhookEndpoint',
             dependent: :destroy

    has_many :oauth_applications,
             class_name: 'BetterTogether::OauthApplication',
             foreign_key: :owner_id,
             dependent: :destroy,
             inverse_of: :owner
    has_many :agent_grants,
             class_name: 'BetterTogether::AgentGrant',
             foreign_key: :operator_id,
             dependent: :destroy,
             inverse_of: :operator
    has_many :granted_agent_grants,
             class_name: 'BetterTogether::AgentGrant',
             foreign_key: :granted_by_id,
             dependent: :nullify,
             inverse_of: :granted_by
    has_many :calendars, foreign_key: :creator_id, class_name: 'BetterTogether::Calendar', dependent: :destroy

    has_many :event_attendances, class_name: 'BetterTogether::EventAttendance', dependent: :destroy
    has_many :event_invitations, class_name: 'BetterTogether::EventInvitation', as: :invitee, dependent: :destroy

    has_many :messaging_grants_given,
             class_name: 'BetterTogether::PersonMessagingGrant',
             foreign_key: :grantor_id,
             dependent: :destroy,
             inverse_of: :grantor
    has_many :messaging_grants_received,
             class_name: 'BetterTogether::PersonMessagingGrant',
             foreign_key: :grantee_id,
             dependent: :destroy,
             inverse_of: :grantee
    has_many :sent_message_requests,
             class_name: 'BetterTogether::MessageRequest',
             foreign_key: :sender_id,
             dependent: :destroy,
             inverse_of: :sender
    has_many :received_message_requests,
             class_name: 'BetterTogether::MessageRequest',
             foreign_key: :recipient_id,
             dependent: :destroy,
             inverse_of: :recipient

    has_many :person_data_exports, class_name: 'BetterTogether::PersonDataExport', dependent: :destroy, inverse_of: :person
    has_many :person_deletion_requests, class_name: 'BetterTogether::PersonDeletionRequest', dependent: :destroy, inverse_of: :person
    has_many :platform_deletion_requests, class_name: 'BetterTogether::PlatformDeletionRequest',
                                          foreign_key: :requested_by_id, dependent: :destroy, inverse_of: :requested_by
    has_many :reviewed_platform_deletion_requests, class_name: 'BetterTogether::PlatformDeletionRequest',
                                                   foreign_key: :reviewed_by_id, dependent: :nullify,
                                                   inverse_of: :reviewed_by
    has_many :person_purge_audits,
             class_name: 'BetterTogether::PersonPurgeAudit',
             dependent: :nullify,
             inverse_of: :person
    has_many :person_checklist_items, class_name: 'BetterTogether::PersonChecklistItem', dependent: :destroy, inverse_of: :person
    has_many :ai_translation_logs,
             class_name: 'BetterTogether::Ai::Log::Translation',
             foreign_key: :initiator_id,
             inverse_of: :initiator,
             dependent: :destroy

    has_one :user_identification,
            lambda {
              where(
                agent_type: 'BetterTogether::User',
                active: true
              )
            },
            as: :identity,
            class_name: 'BetterTogether::Identification'

    # Returns required agreements that this person has not yet accepted
    # @return [ActiveRecord::Relation<BetterTogether::Agreement>] unaccepted required agreements
    def unaccepted_required_agreements
      BetterTogether::ChecksRequiredAgreements.unaccepted_required_agreements(self)
    end

    def accepted_agreement_participants
      agreement_participants.accepted.includes(:agreement).order(accepted_at: :desc)
    end

    def current_agreement_participants
      accepted_agreement_participants.select(&:current_for_agreement?)
    end

    def stale_agreement_participants
      accepted_agreement_participants.select(&:stale_for_agreement?)
    end

    # Returns true if this person has unaccepted required agreements
    # @return [Boolean]
    def unaccepted_required_agreements?
      BetterTogether::ChecksRequiredAgreements.person_has_unaccepted_required_agreements?(self)
    end

    has_one :user,
            through: :user_identification,
            source: :agent,
            source_type: 'BetterTogether::User'

    # True only when a user account with a confirmed email is linked. An unclaimed person (for example an
    # elected official's profile) has no one who can edit it as themself; staff with update rights do.
    def claimed?
      user.present? && user.confirmed_at.present?
    end

    def unclaimed? = !claimed?

    member member_type: 'person',
           joinable_type: 'community'

    member member_type: 'person',
           joinable_type: 'platform'

    slugged :identifier, use: %i[slugged mobility], dependent: :delete_all

    enum :identity_disclosure, { anonymous: 'anonymous', named: 'named' }, prefix: true, validate: true
    validate :naming_opened_by_owner, if: :opening_name?
    # Touches from related records skip save callbacks, so they leave cached names alone.
    # Decided on the instance being saved: commit callbacks can run on another copy of the record.
    after_save :expire_identity_fragments_after_commit, unless: :previously_new_record?
    after_destroy_commit :expire_identity_fragments
    store_attributes :preferences do
      locale String, default: I18n.default_locale.to_s
      time_zone String, default: ENV.fetch('APP_TIME_ZONE', 'America/St_Johns')
      receive_messages_from_members Boolean, default: false
      federate_content Boolean, default: false
      # Personal appearance: a theme id from PlatformThemeConfig.themes (blank = the platform's theme) and a
      # colour mode (auto, light or dark; blank = the platform default).
      theme String
      color_mode String
    end

    store_attributes :notification_preferences do
      notify_by_email Boolean, default: true
      show_conversation_details Boolean, default: false
      notify_on_comments Boolean, default: true
    end

    # Ensure proper coercion and persistence for preferences store attributes
    def locale=(value)
      prefs = (preferences || {}).dup
      prefs['locale'] = value&.to_s
      self.preferences = prefs
    end

    def time_zone=(value)
      prefs = (preferences || {}).dup
      prefs['time_zone'] = value&.to_s
      self.preferences = prefs
    end

    def theme=(value)
      prefs = (preferences || {}).dup
      prefs['theme'] = value.to_s.strip.presence
      self.preferences = prefs
    end

    def color_mode=(value)
      prefs = (preferences || {}).dup
      prefs['color_mode'] = value.to_s.strip.downcase.presence
      self.preferences = prefs
    end

    def receive_messages_from_members=(value)
      prefs = (preferences || {}).dup
      prefs['receive_messages_from_members'] = ActiveModel::Type::Boolean.new.cast(value)
      self.preferences = prefs
    end

    def federate_content=(value)
      prefs = (preferences || {}).dup
      prefs['federate_content'] = ActiveModel::Type::Boolean.new.cast(value)
      self.preferences = prefs
    end

    # Ensure boolean coercion for form submissions ("0"/"1"), regardless of underlying store casting
    def notify_by_email=(value)
      prefs = (notification_preferences || {}).dup
      prefs['notify_by_email'] = ActiveModel::Type::Boolean.new.cast(value)
      self.notification_preferences = prefs
    end

    def show_conversation_details=(value)
      prefs = (notification_preferences || {}).dup
      prefs['show_conversation_details'] = ActiveModel::Type::Boolean.new.cast(value)
      self.notification_preferences = prefs
    end

    def notify_on_comments=(value)
      prefs = (notification_preferences || {}).dup
      prefs['notify_on_comments'] = ActiveModel::Type::Boolean.new.cast(value)
      self.notification_preferences = prefs
    end

    validates :name,
              presence: true
    validates :locale,
              inclusion: { in: -> { I18n.available_locales.map(&:to_s) } },
              allow_nil: true
    validates :theme, inclusion: { in: -> { BetterTogether::PlatformThemeConfig.themes.keys } }, allow_blank: true
    validates :color_mode, inclusion: { in: BetterTogether::PlatformThemeConfig::COLOR_MODES }, allow_blank: true

    # Return email from user if available, otherwise from contact details
    def email
      return user.email if user&.email.present?

      # Fallback to primary email address from contact details
      email_addresses.find(&:primary_flag)&.email
    end

    has_one_attached :profile_image
    has_one_attached :cover_image do |attachable|
      attachable.variant :optimized_jpeg, resize_to_limit: [2400, 600], preprocessed: true
      attachable.variant :optimized_png, resize_to_limit: [2400, 600], preprocessed: true
    end

    scope :anonymized, -> { where.not(anonymized_at: nil) }

    # Resize the profile image before rendering (non-blocking version)
    def profile_image_variant(size)
      return profile_image if profile_image.content_type == 'image/svg+xml'
      return profile_image.variant(resize_to_fill: [size, size]) unless Rails.env.production?

      # In production, avoid blocking .processed calls
      profile_image.variant(resize_to_fill: [size, size])
    end

    # Return a same-origin proxy path so image requests stay compatible with CSP.
    def profile_image_url(size: 300)
      return nil unless profile_image.attached?

      variant = if profile_image.content_type == 'image/svg+xml'
                  profile_image
                else
                  profile_image.variant(resize_to_fill: [size, size])
                end

      BetterTogether::MediaUrlBuilder.proxy_path_for(variant)
    rescue ActiveStorage::FileNotFoundError
      nil
    end

    # Resize the cover image to specific dimensions
    def cover_image_variant(width, height)
      cover_image.variant(resize_to_fill: [width, height])
    end

    def optimized_cover_image
      if cover_image.content_type == 'image/svg+xml'
        # If SVG, return the original without transformation
        cover_image
      elsif cover_image.content_type == 'image/png'
        cover_image.variant(:optimized_png)
      else
        cover_image.variant(:optimized_jpeg)
      end
    end

    # member_communities without the background ones, for lists (host apps still use member_communities).
    has_many :listed_communities, -> { foreground }, through: :person_community_memberships,
                                                     source: :joinable, class_name: 'BetterTogether::Community'

    # Memberships to show on a profile: background communities (see BackgroundCommunityOwner) are left out.
    def listed_community_memberships
      person_community_memberships.where(joinable_id: BetterTogether::Community.foreground.select(:id))
    end

    def valid_event_host_ids
      [id] + person_community_memberships.current.pluck(:joinable_id)
    end

    def github_integrations
      person_platform_integrations.github
    end

    def github_handles
      github_integrations.order(:handle).pluck(:handle).compact_blank.uniq
    end

    def github_profile_urls
      github_integrations.order(:handle).pluck(:profile_url).compact_blank.uniq
    end

    def contribution_records
      contributions.includes(:authorable).order(created_at: :desc)
    end

    def content_contribution_records
      contribution_records.where(authorable_type: BetterTogether::Authorable.listable_models.map(&:name))
    end

    def handle
      identifier
    end

    # Label in the content pickers' search results.
    def picker_label
      select_option_title
    end

    def select_option_title
      "#{name} - @#{handle}"
    end

    def to_s
      name
    end

    # A remote or mirrored profile: its origin decides how it is shown.
    # Every real save: translated names and pictures change no column here. Touches skip save callbacks.
    def expire_identity_fragments_after_commit
      ActiveRecord.after_all_transactions_commit { expire_identity_fragments }
    end

    def expire_identity_fragments
      BetterTogether::PersonIdentity.expire_cache_stamp
    end

    # Chose to be named and did not opt out of credits, so the picture shown in a credit is public.
    def credit_photo_public?
      BetterTogether::PersonIdentity.protection_on? && claimed? && !governed_elsewhere? &&
        identity_disclosure_named? && !anonymous_credits?
    end

    def governed_elsewhere?
      externally_governed_privacy?
    end

    def primary_community_extra_attrs
      { protected: true }
    end

    def primary_calendar
      @primary_calendar ||= begin
        calendar_identifier = "#{identifier}-personal-calendar"

        calendars.find_or_create_by!(
          identifier: calendar_identifier,
          community:
        ) do |calendar|
          calendar.name = I18n.t('better_together.calendars.personal_calendar_name', name: name)
          calendar.privacy = 'private'
          calendar.protected = true
        end
      rescue ActiveRecord::RecordNotUnique
        calendars.find_by!(identifier: calendar_identifier, community:)
      end
    end

    # Once a profile has an account, confirmed or not, only its person opens it, after accepting the
    # profile agreement. This replaces the content publishing agreement; other profiles keep that one.
    def require_publishing_agreement_for_public_visibility
      return super if new_record? || user.blank?
      return unless opening_profile?

      errors.add(:privacy, :only_self) unless ::Current.agent == self
      errors.add(:privacy, :agreement_required) unless BetterTogether::ProfileVisibility.agreement_accepted?(self)
    end

    # Naming yourself to the public, or taking back a credit opt-out, is yours alone to do.
    def naming_opened_by_owner
      errors.add(:identity_disclosure, :only_self) unless ::Current.agent == self
    end

    def opening_name?
      return false if new_record? || !claimed?

      will_save_change_to_identity_disclosure?(to: 'named') || will_save_change_to_anonymous_credits?(to: false)
    end

    def opening_profile?
      will_save_change_to_privacy? && !externally_governed_privacy? &&
        BetterTogether::ProfileVisibility.opening?(privacy_in_database, privacy)
    end

    # The personal community follows downward only: opening it would list it in the communities directory.
    def lower_personal_community_privacy
      return unless community && BetterTogether::ProfileVisibility.opening?(privacy, community.privacy)

      # Written directly: an invalid older community must not stop its person going private.
      community.update_columns(privacy:, updated_at: Time.current) # rubocop:disable Rails/SkipsModelValidations
    end

    def after_record_created
      return unless community

      BetterTogether::Community.where(id: community_id)
                               .where.not(creator_id: id)
                               .update_all(creator_id: id, updated_at: Time.current)
    end

    # Returns all events relevant to this person's calendar view
    # Combines events they're going to, created, and interested in
    def all_calendar_events # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
      @all_calendar_events ||= begin
        # Build a single query to get all relevant events with proper includes
        event_ids = Set.new

        # Get event IDs from calendar entries (going events)
        calendar_event_ids = primary_calendar.calendar_entries.pluck(:event_id)
        event_ids.merge(calendar_event_ids)

        # Get event IDs from attendances (interested events)
        attendance_event_ids = event_attendances.pluck(:event_id)
        event_ids.merge(attendance_event_ids)

        # Get event IDs from created events
        created_event_ids = Event.where(creator_id: id).pluck(:id)
        event_ids.merge(created_event_ids)

        # Single query to fetch all events with necessary includes
        if event_ids.any?
          Event.includes(:string_translations)
               .where(id: event_ids.to_a)
               .to_a
        else
          []
        end
      end
    end

    # Determines the relationship type for an event
    # Returns: :going, :created, :interested, or :calendar
    def event_relationship_for(event)
      # Check if they created it first (highest priority)
      return :created if event.creator_id == id

      # Use memoized attendances to avoid N+1 queries
      @_event_attendances_by_event_id ||= event_attendances.index_by(&:event_id)
      attendance = @_event_attendances_by_event_id[event.id]

      return attendance.status.to_sym if attendance

      # Check if it's in their calendar (for events added directly to calendar)
      @_calendar_event_ids ||= Set.new(primary_calendar.calendar_entries.pluck(:event_id))
      return :going if @_calendar_event_ids.include?(event.id)

      :calendar # Default for calendar events
    end

    # Preloads associations needed for calendar display to avoid N+1 queries
    def preload_calendar_associations!
      # Preload event attendances
      event_attendances.includes(:event).load

      # Preload calendar entries
      primary_calendar.calendar_entries.includes(:event).load

      # Reset memoized variables
      @all_calendar_events = nil
      @_event_attendances_by_event_id = nil
      @_calendar_event_ids = nil

      self
    end

    after_update :lower_personal_community_privacy, if: :saved_change_to_privacy?

    include ::BetterTogether::RemoveableAttachment
  end
end
