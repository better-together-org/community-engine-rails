# frozen_string_literal: true

module BetterTogether
  # The history of a request is for the recipient platform's support staff. Nobody edits it.
  class SupportEventPolicy < PlatformRecordPolicy
    def show?
      BetterTogether::SupportRequestPolicy.new(user, record.support_request).recipient_staff?
    end

    def create?
      false
    end

    def update?
      false
    end

    def destroy?
      false
    end

    class Scope < PlatformRecordPolicy::Scope # rubocop:todo Style/Documentation
      def resolve
        requests = BetterTogether::SupportRequestPolicy::Scope.new(user, BetterTogether::SupportRequest)

        scope.where(support_request_id: requests.handled.select(:id))
      end
    end
  end
end
