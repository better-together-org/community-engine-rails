# frozen_string_literal: true

module BetterTogether
  module Content
    # Renders a collection of BetterTogether::Person records
    class PeopleBlock < Block
      include ::BetterTogether::Content::ResourceBlockAttributes

      FILTERS = %w[all contributors].freeze
      ORDERS = %w[newest name].freeze

      store_attributes :content_data do
        people_filter String, default: 'all'
        people_order  String, default: 'newest'
      end

      validates :people_filter, inclusion: { in: FILTERS }
      validates :people_order, inclusion: { in: ORDERS }

      # A contributor index lists everyone, so this block allows more records than other collections.
      def self.max_item_limit
        500
      end

      def self.extra_permitted_attributes
        super + %i[people_filter people_order]
      end

      def contributors_only?
        people_filter == 'contributors'
      end
    end
  end
end
