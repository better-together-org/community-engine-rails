# frozen_string_literal: true

module BetterTogether
  module Content
    # What the publication issues block lists, and what its cache follows.
    module PublicationBlocksHelper
      # Published issues only, newest first; nothing when the viewer may not open the publication itself.
      def publication_issues_block_collection(block)
        issues = BetterTogether::PublicationIssue
        publication = readable_publication(block)
        return issues.none unless publication

        published_at = issues.arel_table[:published_at]
        policy_scope(issues)
          .where(publication_volume_id: publication.volumes.select(:id))
          .where(published_at.lteq(Time.current))
          .includes(card_includes).newest_first.limit(block.item_limit)
      end

      def readable_publication(block)
        publication = block.publication
        publication if publication && policy(publication).show?
      end

      def card_includes
        [:string_translations, { cover_image_attachment: :blob, volume: { publication: :string_translations } }]
      end

      # Issue cards also show their publication's and volume's names and addresses.
      def issue_parents_fingerprint(block)
        publication = block.publication
        return unless publication

        [publication, *publication.volumes].map(&:cache_key_with_version)
      end
    end
  end
end
