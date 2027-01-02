# frozen_string_literal: true

module BetterTogether
  # Follows and mutes belong to their owner alone. Making one needs read access to the target; stopping one
  # that exists does not.
  class FollowPolicy < PlatformRecordPolicy
    def index?
      user.present?
    end

    def show?
      own?
    end

    def create?
      own? && (stopping? || target_readable?)
    end

    # Stopping is always allowed; starting again needs the target to still be readable.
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

    # A new row must not confirm that something hidden exists, so only an existing one skips the check.
    def stopping?
      record.muted? && record.persisted?
    end

    def own?
      user.present? && agent.present? && record.person_id == agent.id && record_on_current_platform?
    end

    def target_readable?
      target = record.category? ? record.community : record.followable
      return false unless target

      Pundit.policy!(user, target).show?
    end
  end
end
