# frozen_string_literal: true

module BetterTogether
  module ProfileVisibility
    # What an operator looks at before turning the gates on. Counts only; names no one.
    class Report
      def lines
        ['platform,privacy,named_to_public,opted_out_of_credits,claimed,people'] + rows.map { |row| row.join(',') }
      end

      private

      def rows
        BetterTogether::Platform.order(:identifier).flat_map { |platform| platform_rows(platform) }
      end

      def platform_rows(platform)
        claimed = BetterTogether::User.where.not(confirmed_at: nil)
        people = BetterTogether::Person.where(id: BetterTogether::PlatformMembers.new(platform).people.select(:id))

        counts(people, claimed_ids(claimed)).map { |key, count| [platform.identifier, *key, count] }.sort_by(&:to_s)
      end

      def claimed_ids(users)
        BetterTogether::Identification.where(active: true, agent_type: users.klass.name, agent_id: users.select(:id),
                                             identity_type: BetterTogether::Person.name)
                                      .pluck(:identity_id).to_set
      end

      def counts(people, claimed)
        people.pluck(:id, :privacy, :identity_disclosure, :anonymous_credits)
              .map { |id, privacy, disclosure, opted_out| [privacy, disclosure, opted_out, claimed.include?(id)] }
              .tally
      end
    end
  end
end
