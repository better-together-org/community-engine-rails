# frozen_string_literal: true

module BetterTogether
  module Support
    # Moves a request to another status and records who did it.
    class StatusChange
      TIMESTAMPS = { 'resolved' => :resolved_at, 'closed' => :closed_at }.freeze

      def self.call(request:, status:, actor:)
        reopened_by_requester = status == 'open' && request.status_closed? && actor.id == request.requester_id
        finished = TIMESTAMPS.key?(status) && !TIMESTAMPS.key?(request.status)

        BetterTogether::SupportRequest.transaction do
          request.update!(attributes_for(request, status))
          request.events.create!(action: 'status_changed', actor:)
        end
        announce(request, reopened_by_requester:, finished:)
      end

      def self.announce(request, reopened_by_requester:, finished:)
        BetterTogether::Support::Notifications.new(request).reopened if reopened_by_requester
        BetterTogether::Support::EscalationNotice.new(request.parent).resolved if finished && request.parent
      end

      # Closing a resolved request keeps when it was resolved.
      def self.attributes_for(request, status)
        attributes = { status:, resolved_at: (request.resolved_at if status == 'closed'), closed_at: nil }
        attributes[TIMESTAMPS[status]] = Time.current if TIMESTAMPS[status]
        attributes
      end
      private_class_method :announce, :attributes_for
    end
  end
end
