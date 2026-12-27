# frozen_string_literal: true

module BetterTogether
  # Meeting records, including attendance, are read and changed only by the body's records keepers. Minutes reach
  # anyone else only through their page, once it is published to them.
  class GovernanceMeetingPolicy < PlatformRecordPolicy
    include GovernanceKeeping

    def index? = true
    def show? = keeps_records_of?(record.body)
    def create? = keeps_records_of?(record.body)
    def update? = keeps_records_of?(record.body)
    def destroy? = keeps_records_of?(record.body)

    class Scope < Scope # rubocop:todo Style/Documentation
      include GovernanceKeeping

      def resolve
        return platform_scoped.none unless agent

        platform_scoped.where(body_id: kept_bodies)
      end
    end
  end
end
