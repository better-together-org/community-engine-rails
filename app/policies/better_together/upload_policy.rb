# frozen_string_literal: true

module BetterTogether
  # Access control for files
  class UploadPolicy < PlatformRecordPolicy
    def index?
      user.present?
    end

    def show?
      uploader?
    end

    def update?
      uploader?
    end

    def create?
      user.present?
    end

    def download?
      (privacy_public?(record) || uploader?) && record.attached?
    end

    def inline?
      download?
    end

    private

    # Seeded and migrated files have no uploader, and no visitor or account may be taken for one.
    def uploader?
      agent.present? && record.creator_id == agent.id
    end

    # Filtering and sorting for files according to permissions and context
    class Scope < PlatformRecordPolicy::Scope
      def resolve
        return scope.none unless agent

        platform_scoped.with_creator(agent).order(created_at: :desc)
      end
    end
  end
end
