# frozen_string_literal: true

module BetterTogether
  # Imports or updates a mirrored Event record from a connected remote platform.
  # rubocop:disable Metrics/ClassLength -- Event service requires timezone validation and
  #   event-host management that the simpler Post/Page services do not.
  class FederatedEventMirrorService
    include ::BetterTogether::Federation::MirroredIdentifierResolution

    def initialize(connection:, remote_attributes:, remote_id:, preserve_remote_uuid: false, source_updated_at: nil)
      @connection = connection
      @remote_attributes = remote_attributes.to_h.with_indifferent_access
      @remote_id = remote_id.to_s
      @preserve_remote_uuid = preserve_remote_uuid
      @source_updated_at = source_updated_at
    end

    def call
      authorize_mirroring!

      with_stale_object_retry do
        event = find_or_initialize_event
        assign_attributes(event)
        ensure_source_platform_host(event)
        event.save!
        event
      rescue ActiveRecord::RecordNotUnique
        # Two concurrent syncs raced on INSERT; reload the winner and apply our attributes.
        event = reload_after_concurrent_insert
        assign_attributes(event)
        ensure_source_platform_host(event)
        event.save!
        event
      end
    end

    private

    # Two overlapping syncs raced on UPDATE; reload and retry once rather
    # than dropping the whole mirrored event.
    def with_stale_object_retry
      attempts = 0
      begin
        yield
      rescue ActiveRecord::StaleObjectError
        attempts += 1
        raise unless attempts <= 1

        retry
      end
    end

    attr_reader :connection, :remote_attributes, :remote_id, :preserve_remote_uuid, :source_updated_at

    def authorize_mirroring!
      result = ::BetterTogether::Content::FederatedContentAuthorizer.call(
        connection:,
        content_or_type: ::BetterTogether::Event,
        action: :mirror
      )

      return if result.allowed?

      raise ArgumentError, mirroring_not_authorized_message(result.reason)
    end

    def find_or_initialize_event
      return find_or_initialize_event_by_source_id unless mirror_with_remote_uuid?

      existing_event_with_remote_uuid || existing_event_by_source_id || ::BetterTogether::Event.new(id: remote_id)
    end

    def find_or_initialize_event_by_source_id
      ::BetterTogether::Event.find_or_initialize_by(platform: target_platform, source_id: remote_id)
    end

    def existing_event_with_remote_uuid
      ::BetterTogether::Event.find_by(id: remote_id, platform: target_platform)
    end

    def existing_event_by_source_id
      ::BetterTogether::Event.find_by(platform: target_platform, source_id: remote_id)
    end

    def reload_after_concurrent_insert
      record = if mirror_with_remote_uuid?
                 existing_event_with_remote_uuid || existing_event_by_source_id
               else
                 existing_event_by_source_id
               end

      return record if record

      raise_uuid_collision_if_applicable!
      raise ::ActiveRecord::RecordNotFound,
            "Event not found after concurrent INSERT for remote_id=#{remote_id}"
    end

    # Raises RecordInvalid when an event with the remote UUID already exists under a
    # different platform. This is a permanent cross-platform UUID collision, not a
    # transient race; FederatedContentIngestService treats RecordInvalid with an
    # identifier:taken error as a mirrored-identifier conflict and continues the batch.
    def raise_uuid_collision_if_applicable!
      return unless mirror_with_remote_uuid? && ::BetterTogether::Event.exists?(id: remote_id)

      stub = ::BetterTogether::Event.new
      stub.errors.add(:identifier, :taken,
                      message: 'UUID conflicts with an existing event on another platform')
      raise ::ActiveRecord::RecordInvalid, stub
    end

    def assign_attributes(event)
      event.assign_attributes(attributes_for(event))
    end

    def attributes_for(event)
      common_event_mirror_attributes(event).merge(
        starts_at: remote_attributes[:starts_at],
        ends_at: remote_attributes[:ends_at],
        date_precision: remote_attributes[:date_precision].presence || 'time',
        duration_minutes: remote_attributes[:duration_minutes],
        registration_url: remote_attributes[:registration_url],
        timezone: normalized_timezone
      )
    end

    def common_event_mirror_attributes(record)
      {
        name: remote_attributes[:name],
        description: remote_attributes[:description],
        identifier: normalized_identifier(record),
        privacy: normalized_privacy,
        creator_id: local_creator_id,
        platform: target_platform,
        source_id: effective_preserve_remote_uuid? ? nil : remote_id,
        source_updated_at: normalized_source_updated_at,
        last_synced_at: Time.current
      }
    end

    def resolve_local_creator(remote_id)
      return nil if remote_id.blank?

      ::BetterTogether::Person.where(id: remote_id).pick(:id)
    end

    # Credits the platform this event actually originated on — the remote
    # peer we're mirroring from — not literally connection.source_platform,
    # which reflects who initiated the connection, not who's local.
    def ensure_source_platform_host(event)
      origin_platform = connection.remote_platform || connection.source_platform
      return if event.event_hosts.any? { |hosting| hosting.host == origin_platform }

      event.event_hosts.build(host: origin_platform)
    end

    def normalized_identifier(event)
      # Preserve the existing identifier on a repeat sync — avoids churn on slug/history.
      return event.identifier if event.persisted?

      mirrored_identifier_for(
        content_type: 'event',
        remote_identifier: remote_attributes[:identifier],
        remote_id:,
        model_class: ::BetterTogether::Event,
        exclude_id: event.id
      )
    end

    def normalized_timezone
      timezone = remote_attributes[:timezone].presence || 'UTC'
      TZInfo::Timezone.get(timezone)
      timezone
    rescue TZInfo::InvalidTimezoneIdentifier
      'UTC'
    end

    def normalized_source_updated_at
      return source_updated_at if source_updated_at.present?
      return remote_attributes[:updated_at] if remote_attributes[:updated_at].present?

      Time.current
    end

    def normalized_privacy
      remote_attributes[:privacy].presence || 'public'
    end

    def local_creator_id
      resolve_local_creator(remote_attributes[:creator_id])
    end

    # source_platform/target_platform reflect who initiated the connection,
    # not who's local — mirrored content must be stored under the actual
    # local platform, not literally connection.target_platform.
    def target_platform
      connection.local_platform || connection.target_platform
    end

    def preserve_remote_uuid?
      preserve_remote_uuid
    end

    def effective_preserve_remote_uuid?
      preserve_remote_uuid? && !same_instance_connection?
    end

    def mirror_with_remote_uuid?
      effective_preserve_remote_uuid? && uuid?(remote_id)
    end

    def same_instance_connection?
      connection.source_platform.local_hosted? && connection.target_platform.local_hosted?
    end

    def uuid?(value)
      /\A[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\z/i.match?(value.to_s)
    end

    def mirroring_not_authorized_message(reason)
      I18n.t(
        'better_together.federation.mirroring.errors.not_authorized',
        content_type: I18n.t('better_together.federation.mirroring.content_types.event'),
        reason:
      )
    end
  end
end
# rubocop:enable Metrics/ClassLength
