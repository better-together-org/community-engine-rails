# frozen_string_literal: true

module BetterTogether
  # Authorization policy for user safety reports.
  class ReportPolicy < PlatformRecordPolicy
    def index?
      user.present?
    end

    def show?
      user.present? && (own? || can_review_safety_disclosures?(record.platform || current_platform))
    end

    def new?
      create?
    end

    def create?
      user.present? && record.reportable.present? && own? && !self_report? &&
        reportable_readable?
    end

    def add_followup?
      user.present? && own? && record.safety_case.present?
    end

    # Restricts report visibility to the reporting person and platform managers.
    class Scope < PlatformRecordPolicy::Scope
      def resolve
        return platform_scoped if permitted_to?('manage_platform_safety', current_platform)
        return scope.none unless agent

        platform_scoped.where(reporter: agent).order(created_at: :desc)
      end
    end

    private

    # A report nobody filed is nobody's own.
    def own?
      agent.present? && record.reporter == agent
    end

    # A broadcast can be reported only by someone it can be shown to.
    def reportable_readable?
      return true unless record.reportable.is_a?(BetterTogether::Broadcast)

      BroadcastPolicy.new(user, record.reportable).show?
    end

    def self_report?
      return true if record.reporter == record.reportable

      owned_by_agent?(record.reportable)
    end

    def owned_by_agent?(reportable)
      return true if reportable.respond_to?(:creator) && reportable.creator == agent
      return true if reportable.respond_to?(:author) && reportable.author == agent
      return true if reportable.respond_to?(:authors) && reportable.authors.include?(agent)

      false
    end
  end
end
