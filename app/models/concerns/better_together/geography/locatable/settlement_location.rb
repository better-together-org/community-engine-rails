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

        # Locates the record at the settlement with this identifier. Blank clears a settlement location only, so
        # sending back the nil read for a street address changes nothing.
        def settlement_identifier=(value)
          @settlement_identifier_error = nil
          if value.blank?
            clear_location if location&.location.is_a?(::BetterTogether::Geography::Settlement)
          else
            locate_at_settlement(value.to_s)
          end
        end

        def locate_at_settlement(identifier)
          settlement = ::BetterTogether::Geography::Settlement.find_by(identifier: identifier.strip.downcase)
          if settlement
            location_to_assign.location = settlement
          else
            @settlement_identifier_error = identifier
          end
        end

        # The two location inputs can arrive together, in either order: a blank one never removes a place just set,
        # and setting a place takes back an earlier clear.
        def clear_location
          location&.mark_for_destruction unless location&.new_record? || location&.changed?
        end

        def location_to_assign
          location&.reload if location&.marked_for_destruction?
          location || build_location
        end

        def settlement_identifier_must_exist
          errors.add(:settlement_identifier, :invalid) if @settlement_identifier_error
        end

        private :locate_at_settlement, :clear_location, :location_to_assign, :settlement_identifier_must_exist
      end
    end
  end
end
