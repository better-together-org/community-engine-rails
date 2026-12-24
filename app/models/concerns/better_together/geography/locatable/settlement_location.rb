# frozen_string_literal: true

module BetterTogether
  module Geography
    module Locatable
      # +settlement_identifier+ for a record with a `location` (a has_one LocatableLocation): the settlement the
      # record is located at, read and set by its identifier. An unknown identifier is rejected, never created.
      module SettlementLocation
        extend ActiveSupport::Concern

        included do
          validate :settlement_identifier_must_exist
        end

        # The settlement identifier when the record is located at a settlement, else nil.
        def settlement_identifier
          place = location&.location
          place.identifier if place.is_a?(::BetterTogether::Geography::Settlement)
        end

        # Locates the record at the settlement with this identifier; blank clears the location.
        def settlement_identifier=(value)
          @settlement_identifier_error = nil
          if value.blank?
            location&.mark_for_destruction
          else
            locate_at_settlement(value.to_s)
          end
        end

        def locate_at_settlement(identifier)
          settlement = ::BetterTogether::Geography::Settlement.find_by(identifier: identifier.strip.downcase)
          if settlement
            (location || build_location).location = settlement
          else
            @settlement_identifier_error = identifier
          end
        end

        def settlement_identifier_must_exist
          errors.add(:settlement_identifier, :invalid) if @settlement_identifier_error
        end

        private :locate_at_settlement, :settlement_identifier_must_exist
      end
    end
  end
end
