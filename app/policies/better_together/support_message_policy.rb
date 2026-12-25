# frozen_string_literal: true

module BetterTogether
  # A message follows its request. Internal notes are for the recipient platform's support staff only.
  class SupportMessagePolicy < PlatformRecordPolicy
    def show?
      record.kind_internal_note? ? request_policy.recipient_staff? : request_policy.show?
    end

    def create?
      # Nobody writes in another person's name.
      return false if written_as_someone_else?
      return request_policy.add_internal_note? if record.kind_internal_note?

      record.kind_reply? && request_policy.reply?
    end
    alias new? create?

    def update?
      false
    end

    def destroy?
      false
    end

    private

    def written_as_someone_else?
      record.new_record? && record.author_id.present? && record.author_id != agent&.id
    end

    def request_policy
      @request_policy ||= BetterTogether::SupportRequestPolicy.new(user, record.support_request)
    end

    class Scope < PlatformRecordPolicy::Scope # rubocop:todo Style/Documentation
      def resolve
        return scope.none unless agent

        requests = BetterTogether::SupportRequestPolicy::Scope.new(user, BetterTogether::SupportRequest)

        scope.where(support_request_id: requests.resolve.select(:id)).where.not(kind: 'internal_note')
             .or(scope.where(support_request_id: requests.handled.select(:id)))
      end
    end
  end
end
