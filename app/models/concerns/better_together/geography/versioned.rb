# frozen_string_literal: true

module BetterTogether
  module Geography
    # Dated names and boundaries of a place (PlaceVersion).
    module Versioned
      extend ActiveSupport::Concern

      included do
        has_many :versions, class_name: 'BetterTogether::Geography::PlaceVersion', as: :place, inverse_of: :place,
                            dependent: :destroy
      end

      # The version in force on +date+, the latest started when two overlap. Uses preloaded versions when there are
      # some (listings), otherwise one query.
      def version_on(date)
        return versions.on(date).chronological.last unless versions.loaded?

        versions.select { |version| version.in_force_on?(date) }.max_by(&:valid_from)
      end

      def current_version
        version_on(Time.zone.today)
      end
    end
  end
end
