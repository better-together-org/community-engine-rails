# frozen_string_literal: true

module BetterTogether
  module Content
    # The latest published issues of one publication.
    class PublicationIssuesBlock < Block
      store_attributes :content_data do
        publication_id String, default: ''
        item_limit Integer, default: 4
      end

      MAX_ITEMS = 24

      validates :publication_id, presence: true
      validates :item_limit, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: MAX_ITEMS }

      def self.extra_permitted_attributes
        super + %i[publication_id item_limit]
      end

      def self.seed_references
        { publication: { to: :publication, many: false } }
      end

      def publication=(record)
        self.publication_id = record&.id.to_s
      end

      def publication
        return nil if publication_id.blank?

        BetterTogether::Publication.in_current_platform(platform).find_by(id: publication_id)
      end
    end
  end
end
