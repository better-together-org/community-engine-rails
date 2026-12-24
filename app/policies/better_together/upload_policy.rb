# frozen_string_literal: true

module BetterTogether
  # Access control for files
  class UploadPolicy < PlatformRecordPolicy
    prepend BetterTogether::HeldContentPolicy

    def index?
      user.present?
    end

    def show?
      user.present? && record.creator == agent
    end

    def update?
      user.present? && record.creator == agent
    end

    def create?
      user.present?
    end

    def download?
      !withheld? && (privacy_public?(record) || record.creator == agent) &&
        record.attached?
    end

    def inline?
      download?
    end

    # Filtering and sorting for files according to permissions and context
    class Scope < PlatformRecordPolicy::Scope
      prepend BetterTogether::HeldContentScope

      def resolve
        platform_scoped.with_creator(agent).order(created_at: :desc)
      end
    end
  end
end
