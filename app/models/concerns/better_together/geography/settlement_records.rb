# frozen_string_literal: true

module BetterTogether
  module Geography
    # A settlement's dated municipal statuses and external identifiers.
    module SettlementRecords
      extend ActiveSupport::Concern

      included do
        has_many :hazard_alert_coverages, class_name: 'BetterTogether::HazardAlerts::Coverage', dependent: :destroy
        has_many :statuses, class_name: 'BetterTogether::Geography::SettlementStatus', inverse_of: :settlement,
                            dependent: :destroy
        has_many :identifiers, class_name: 'BetterTogether::Geography::SettlementIdentifier',
                               inverse_of: :settlement, dependent: :destroy
      end

      class_methods do
        def with_identifier(scheme, value)
          joins(:identifiers).find_by(SettlementIdentifier.table_name => { scheme:, value: })
        end
      end

      # Uses the preloaded statuses when there are some (listings), otherwise one query.
      def status_on(date)
        return statuses.on(date).latest_first.first unless statuses.loaded?

        statuses.select { |status| status.in_force_on?(date) }.min_by(&:recency_key)
      end

      def current_status
        status_on(Time.zone.today)
      end

      def identifier_for(scheme)
        return identifiers.find_by(scheme:)&.value unless identifiers.loaded?

        identifiers.find { |identifier| identifier.scheme == scheme }&.value
      end
    end
  end
end
