# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # Alerts are public government warnings. The feed owns them: nobody creates,
    # edits or deletes one by hand.
    class AlertPolicy < BetterTogether::ApplicationPolicy
      def index?
        true
      end

      def show?
        record.ended_at.nil?
      end

      def create?
        false
      end

      def update?
        false
      end

      def destroy?
        false
      end

      # The rows of alerts this person may list.
      class Scope < BetterTogether::ApplicationPolicy::Scope
        def resolve
          scope.current
        end
      end
    end
  end
end
