# frozen_string_literal: true

module BetterTogether
  # For records whose words are whatever their type translates, such as content blocks.
  module MonitorsTranslations
    extend ActiveSupport::Concern

    included do
      include BetterTogether::Monitorable

      def self.monitored_attributes
        try(:mobility_attributes).to_a.map(&:to_sym)
      end
    end
  end
end
