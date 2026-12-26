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

      # Everything the block shows this viewer, or nil when the body is not one they may see. The views render
      # from this and the cache stamp digests it, so the two cannot disagree.
      def governance_block_data(block)
        body = governance_block_body(block)
        return unless body

        block.is_a?(BetterTogether::Content::GovernanceRosterBlock) ? roster_data(block, body) : offices_data(body)
      end

      # Changes whenever anything shown would: a term, an office, a name, or what this viewer may open.
      def governance_block_fingerprint(block)
        data = governance_block_data(block)

        Digest::SHA1.hexdigest(data ? data.map { |key, rows| [key, rows.map { |row| row_stamp(row) }] }.to_s : '')
      end

      # A name is on the public record; a photo and a link need a profile this viewer may see.
      def governance_profile_visible?(person)
        policy(person).show?
      end

      private

      def roster_data(block, body)
        date = block.as_of_date
        current = if date
                    BetterTogether::Governance::Roster.held_on(body, date, listed_only: true)
                  else
                    BetterTogether::Governance::Roster.current(body, listed_only: true)
                  end
        former = block.show_past? ? BetterTogether::Governance::Roster.former(body, listed_only: true) : nil

        { current: current.to_a, former: former ? former.reorder(ends_at: :desc).to_a : [] }
      end

      # Offices in the order the body lists them. Held offices with nobody listed are not called vacant.
      def offices_data(body)
        holders = BetterTogether::Governance::Roster.current(body, listed_only: true).to_a.group_by(&:role_id)
        held = BetterTogether::Governance::Roster.current(body).pluck(:role_id)
        offices = BetterTogether::Governance::Board.new(body, current_user).office_roles

        { offices: offices.map { |role| [role, holders.fetch(role.id, []), held.include?(role.id)] } }
      end

      def row_stamp(row)
        return term_stamp(row) unless row.is_a?(Array)

        role, holders, held = row
        [role.id, role.name, role.description.to_s, held, holders.map { |term| term_stamp(term) }]
      end

      def term_stamp(term)
        person = term.member

        [term.id, term.updated_at.to_f, term.governance_mandate.updated_at.to_f, term.role.name, person.name,
         person.updated_at.to_f, governance_profile_visible?(person)]
      end
    end
  end
end
