# frozen_string_literal: true

module BetterTogether
  # What someone has read belongs to them alone. No role reads another person's.
  class PostReadStatePolicy < PlatformRecordPolicy
    def index?
      user.present?
    end

    def show?
      own?
    end

    # Marking read needs the post to be readable.
    def create?
      own? && record.post.present? && PostPolicy.new(user, record.post).show?
    end

    def update?
      create?
    end

    def destroy?
      own?
    end

    # Only the person's own rows on this platform.
    class Scope < PlatformRecordPolicy::Scope
      def resolve
        return scope.none unless agent

        platform_scoped.where(person_id: agent.id)
      end
    end

    private

    def own?
      user.present? && agent.present? && record.person_id == agent.id && record_on_current_platform?
    end
  end
end
