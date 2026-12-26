# frozen_string_literal: true

module BetterTogether
  # Builds a fully destructive inventory for prelaunch account cleanup.
  # rubocop:disable-next Metrics/ClassLength
  class PersonHardDeletionInventory
    DELETE_ONLY_MODELS = [
      'BetterTogether::MembershipEvent',
      'BetterTogether::ConversationParticipant',
      'BetterTogether::PersonCommunityMembership',
      'BetterTogether::PersonPlatformMembership'
    ].freeze

    # Working on someone else's support request must not delete it: a purge leaves these rows to the
    # database, which empties the reference when the person goes.
    DATABASE_NULLIFIED_KEYS = [
      'BetterTogether::SupportRequest#assignee',
      'BetterTogether::SupportMessage#author',
      'BetterTogether::SupportEvent#actor'
    ].freeze

    class << self
      def call(person:)
        new(person:).call
      end
    end

    attr_reader :person, :user

    def initialize(person:)
      @person = person
      @user = person.user
    end

    def call
      explicit_entries = transform_explicit_entries(BetterTogether::PersonDeletionInventory.call(person:).fetch(:entries))
      reflection_entries = reflected_owner_entries
      owned_entries = [owned_primary_community_entry].compact

      {
        generated_at: Time.current.iso8601,
        deletion_mode: 'hard_delete',
        person_id: person.id,
        user_id: user&.id,
        entries: deduplicate_entries(explicit_entries + reflection_entries + owned_entries)
      }
    end

    private

    def reflected_owner_entries
      [
        reflected_entries_for(owner: user, owner_label: 'user'),
        reflected_entries_for(owner: person, owner_label: 'person')
      ].flatten
    end

    def transform_explicit_entries(entries)
      entries.reject { |entry| DATABASE_NULLIFIED_KEYS.include?(entry.fetch(:key)) }.map do |entry|
        entry.merge(
          action: hard_delete_action_for_model(entry.fetch(:model)),
          original_action: entry.fetch(:action)
        )
      end
    end

    # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength
    def reflected_entries_for(owner:, owner_label:)
      return [] unless owner

      owner.class.reflect_on_all_associations.filter_map do |reflection|
        next unless includable_reflection?(reflection)

        records = extract_records(owner, reflection)
        next if records.empty?

        {
          key: "#{owner_label}.#{reflection.name}",
          action: hard_delete_action_for_model(records.first.class.name),
          original_action: 'destroy',
          kind: 'owner_reflection',
          model: records.first.class.name,
          count: records.size,
          ids: records.map { |record| record.id.to_s },
          reflection: reflection.name.to_s,
          dependent: reflection.options[:dependent].to_s
        }
      end
    end

    def includable_reflection?(reflection)
      reflection.options[:through].blank? && direct_destroyable_reflection?(reflection)
    end

    def direct_destroyable_reflection?(reflection)
      return false unless %i[has_one has_many].include?(reflection.macro)

      reflection.options[:dependent].present?
    end

    def extract_records(owner, reflection)
      value = owner.public_send(reflection.name)
      value.respond_to?(:to_ary) ? value.to_a.compact : Array.wrap(value).compact
    rescue StandardError
      []
    end

    def owned_primary_community_entry
      return unless person.community_id.present?

      community = BetterTogether::Community.find_by(id: person.community_id, creator_id: person.id)
      return unless community

      {
        key: 'person.owned_primary_community',
        action: 'destroy',
        original_action: 'destroy',
        kind: 'owned_primary_community',
        model: community.class.name,
        count: 1,
        ids: [community.id.to_s]
      }
    end

    def hard_delete_action_for_model(model_name)
      return 'delete' if DELETE_ONLY_MODELS.include?(model_name)

      'destroy'
    end

    def deduplicate_entries(entries)
      seen = {}

      entries.each_with_object([]) do |entry, deduped|
        normalized_ids = Array(entry.fetch(:ids)).map(&:to_s).sort
        identity = [entry.fetch(:key), entry.fetch(:model), normalized_ids]
        next if normalized_ids.empty? || seen[identity]

        seen[identity] = true
        deduped << entry.merge(count: normalized_ids.size, ids: normalized_ids)
      end
    end
  end
end
