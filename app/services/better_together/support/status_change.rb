# frozen_string_literal: true

module BetterTogether
  module Support
    # Moves a request to another status and records who did it.
    class StatusChange
      TIMESTAMPS = { 'resolved' => :resolved_at, 'closed' => :closed_at }.freeze

      def self.call(request:, status:, actor:)
        BetterTogether::SupportRequest.transaction do
          attributes = { status:, resolved_at: nil, closed_at: nil }
          attributes[TIMESTAMPS[status]] = Time.current if TIMESTAMPS[status]
          request.update!(attributes)
          request.events.create!(action: 'status_changed', actor:)
        end
      end
    end
  end
end
