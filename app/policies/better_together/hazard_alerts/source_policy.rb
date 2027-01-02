# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # Hazard alert sources are host configuration, for host stewards only.
    class SourcePolicy < BetterTogether::HazardAlertsPolicy
      def create?
        false
      end

      def destroy?
        false
      end

      # The rows of sources this person may list.
      class Scope < BetterTogether::ApplicationPolicy::Scope
        def resolve
          BetterTogether::HazardAlertsPolicy.new(user, :hazard_alerts).index? ? scope.all : scope.none
        end
      end
    end
  end
end
