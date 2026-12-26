# frozen_string_literal: true

module BetterTogether
  # Access control for files
  class UploadPolicy < PlatformRecordPolicy
    prepend BetterTogether::HeldContentPolicy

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
      !withheld? && (privacy_public?(record) || uploader?) && record.attached?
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
      prepend BetterTogether::HeldContentScope

      def resolve
        return scope.none unless agent

        platform_scoped.with_creator(agent).order(created_at: :desc)
      end
    end

    # Files that can be placed in a block: the actor's own and, for those who manage the platform, its public files.
    # Imported files have no uploader, so without this nobody could choose them.
    class SelectableScope < Scope
      def resolve
        return super unless agent && manages_platform?

        super.or(platform_scoped.where(privacy: 'public').order(created_at: :desc))
      end

      private

      def manages_platform?
        permitted_to?('manage_platform_settings', current_platform) || permitted_to?('manage_platform', current_platform)
      end
    end
  end
end
