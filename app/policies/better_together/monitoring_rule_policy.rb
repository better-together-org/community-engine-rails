# frozen_string_literal: true

module BetterTogether
  # The watch list belongs to the platform's safety reviewers. Members never see it.
  class MonitoringRulePolicy < PlatformRecordPolicy
    PERMISSION = 'manage_platform_safety'

    def index?
      reviewer?
    end

    def show?
      reviewer? && record_on_current_platform?
    end

    def create?
      reviewer? && record_on_current_platform?
    end

    def update?
      create?
    end

    def destroy?
      create?
    end

    # This platform's rules, for its reviewers.
    class Scope < PlatformRecordPolicy::Scope
      def resolve
        return scope.none unless permitted_to?(PERMISSION, current_platform)

        platform_scoped
      end
    end

    private

    def reviewer?
      user.present? && permitted_to?(PERMISSION, current_platform)
    end
  end
end
