# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # Hazard alert coverages are host configuration, for host stewards only.
    class CoveragePolicy < BetterTogether::HazardAlertsPolicy
      def create?
        false
      end

      # A coverage has no switch; it changes only through the loader.
      def update?
        false
      end

      def destroy?
        false
      end

      # The rows of coverages this person may list.
      class Scope < BetterTogether::ApplicationPolicy::Scope
        def resolve
          BetterTogether::HazardAlertsPolicy.new(user, :hazard_alerts).index? ? scope.all : scope.none
        end
      end
    end
  end
end
