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

    # An invoice or receipt is the platform's record of a sale: the buyer who is its creator may read it, not rewrite it.
    def update?
      uploader? && !order_document?
    end

    def create?
      user.present?
    end

    def download?
      (privacy_public?(record) || uploader? || stewards_order_document?) && record.attached?
    end

    def order_document?
      BetterTogether::Billing::OrderDocument.exists?(upload_id: record.id)
    end

    # The invoice or receipt of a sale the platform's stewards manage can be downloaded by them too.
    def stewards_order_document?
      return false unless user.present?

      order = BetterTogether::Billing::OrderDocument.find_by(upload_id: record.id)&.order
      order.present? && BetterTogether::Billing::OrderPolicy.new(user, order).sale?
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
