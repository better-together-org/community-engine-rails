# frozen_string_literal: true

module BetterTogether
  module Content
    # What the governance blocks show. A page is public, so only listed holders appear, even to whoever keeps
    # the records, and only for a body this viewer may see.
    module GovernanceBlocksHelper
      def governance_block_body(block)
        return if block.body_id.blank?

        body = policy_scope(BetterTogether::Community).find_by(id: block.body_id)
        body if body.is_a?(BetterTogether::GoverningBody)
      end

      def governance_block_collection(block)
        body = governance_block_body(block)
        return BetterTogether::PersonCommunityMembership.none unless body

        governance_block_terms(block, body)
      end

      def governance_block_current(block, body)
        date = block.try(:as_of_date)
        return BetterTogether::Governance::Roster.held_on(body, date, listed_only: true) if date

        BetterTogether::Governance::Roster.current(body, listed_only: true)
      end

      def governance_block_former(body)
        BetterTogether::Governance::Roster.former(body, listed_only: true).reorder(ends_at: :desc)
      end

      # Offices in the order the body lists them. Held offices with nobody listed are not called vacant.
      def governance_block_offices(body)
        holders = BetterTogether::Governance::Roster.current(body, listed_only: true).to_a.group_by(&:role_id)
        held = BetterTogether::Governance::Roster.current(body).pluck(:role_id)

        BetterTogether::Governance::Board.new(body, current_user).office_roles.map do |role|
          [role, holders.fetch(role.id, []), held.include?(role.id)]
        end
      end

      # A name is on the public record; a photo and a link need a profile this viewer may see.
      def governance_profile_visible?(person)
        policy(person).show?
      end

      # People and offices change without their memberships changing, so caches key on them too.
      def governance_block_fingerprint(collection)
        records = collection.except(:preload).to_a
        stamps = records.flat_map { |term| [term.member, term.role, term.governance_mandate] }

        Digest::SHA1.hexdigest(stamps.map { |record| "#{record.id}:#{record.updated_at.to_f}" }.join(','))
      end

      private

      def governance_block_terms(block, body)
        return governance_block_current(block, body) unless block.try(:show_past?)

        BetterTogether::Governance::Roster.holdings(body, listed_only: true).recorded
      end
    end
  end
end
