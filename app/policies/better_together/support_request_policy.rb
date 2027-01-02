# frozen_string_literal: true

module BetterTogether
  # Who may see and act on a support request. Three ways in, all on the current platform:
  # the requester; support staff of the recipient platform; and support staff of a hosted
  # platform for what it sent to its operator. Staff never see unconfirmed requests.
  class SupportRequestPolicy < PlatformRecordPolicy
    def index?
      user.present?
    end

    # The staff queue of the platform being served.
    def queue?
      support_staff?(current_platform)
    end

    # Anyone may ask for help; bot defence and rate limits guard the public form.
    # A new request is in the asker's own name and carries no staff decisions.
    def create?
      !record.is_a?(BetterTogether::SupportRequest) || !record.new_record? || plain_new_request?
    end
    alias new? create?

    def show?
      requester? || recipient_staff? || origin_staff?
    end

    def reply?
      show? && !record.status_closed?
    end
    alias close? reply?

    def reopen?
      record.status_closed? && (requester? || recipient_staff?)
    end

    # Internal notes and history. Never for the person who asked, whatever their role.
    def private_record?
      recipient_staff? && !(agent && record.requester_id == agent.id)
    end

    # Claim, assign and change status.
    def update?
      recipient_staff?
    end
    alias add_internal_note? private_record?

    def escalate?
      recipient_staff? && !record.sent_to_operator? && !record.status_closed? && !escalation_in_progress? &&
        BetterTogether::Support::RecipientResolver.operator_for(record.platform).present?
    end

    # For the holder of the emailed link (the controller checks the token). Never staff rights.
    def guest_show?
      record.from_guest? && record.platform_id == current_platform&.id
    end

    def guest_confirm?
      guest_show? && record.status_unconfirmed?
    end

    def guest_reply?
      guest_show? && !record.status_unconfirmed? && !record.status_closed?
    end

    # Closing is the end state. Nobody deletes a request.
    def destroy?
      false
    end

    def requester?
      agent.present? && record.requester_id == agent.id && record.platform_id == current_platform&.id
    end

    def recipient_staff?
      !record.status_unconfirmed? && record.recipient_platform_id == current_platform&.id &&
        support_staff?(current_platform)
    end

    def origin_staff?
      !record.status_unconfirmed? && record.sent_to_operator? && record.platform_id == current_platform&.id &&
        support_staff?(current_platform)
    end

    private

    def plain_new_request?
      own_new_request? && record.assignee_id.nil? && record.parent_id.nil? && starting_status?
    end

    # Filed on the platform being served, in the asker's own name (nobody's, for a guest).
    def own_new_request?
      record.platform_id == current_platform&.id && record.requester_id == agent&.id
    end

    # Without an account the request waits for email confirmation before staff see it.
    def starting_status?
      record.status_unconfirmed? || (agent.present? && record.status_open?)
    end

    def escalation_in_progress?
      record.escalations.where.not(status: %w[resolved closed]).exists?
    end

    def support_staff?(platform)
      platform.present? && permitted_to?('manage_platform_support', platform)
    end

    # The staff queue: what this person handles, and nothing they asked for themselves.
    class Queue < PlatformRecordPolicy::Scope
      def resolve
        BetterTogether::SupportRequestPolicy::Scope.new(user, scope).handled
      end
    end

    class Scope < PlatformRecordPolicy::Scope # rubocop:todo Style/Documentation
      def resolve
        return scope.none unless agent && current_platform

        visible = own_requests
        visible = visible.or(addressed_here).or(sent_to_operator) if support_staff?
        visible
      end

      # Requests whose internal notes and history this person may read.
      def handled
        return scope.none unless agent && current_platform && support_staff?

        # IS DISTINCT FROM keeps guests' requests, which have no requester.
        addressed_here.where(scope.arel_table[:requester_id].is_distinct_from(agent.id))
      end

      private

      def own_requests
        scope.where(platform_id: current_platform.id, requester_id: agent.id)
      end

      def addressed_here
        scope.confirmed.where(recipient_platform_id: current_platform.id)
      end

      def sent_to_operator
        scope.confirmed.where(platform_id: current_platform.id).where.not(recipient_platform_id: current_platform.id)
      end

      def support_staff?
        permitted_to?('manage_platform_support', current_platform)
      end
    end
  end
end
