# frozen_string_literal: true

module BetterTogether
  module Geography
    # An external id for a settlement (Wikidata, a national statistics code ...), unique per scheme. The schemes
    # come from BetterTogether.settlement_identifier_schemes, which hosts extend.
    class SettlementIdentifier < ApplicationRecord
      belongs_to :settlement, class_name: 'BetterTogether::Geography::Settlement', inverse_of: :identifiers

      validates :scheme, inclusion: { in: ->(_) { BetterTogether.settlement_identifier_schemes } },
                         uniqueness: { scope: :settlement_id }
      validates :value, presence: true, uniqueness: { scope: :scheme }
    end
  end
end
