# frozen_string_literal: true

module BetterTogether
  # Delivers a due broadcast exactly once. The row lock and the status change commit together with the
  # notices, so a retry, a second job or a cancelled schedule sends nothing more.
  class BroadcastDeliveryJob < ApplicationJob
    queue_as :notifications

    def perform(broadcast_id)
      broadcast = BetterTogether::Broadcast.find_by(id: broadcast_id)
      return unless broadcast

      event = broadcast.with_lock { deliver(broadcast) if broadcast.due? }
      # Queued after the commit, so the delivery job can always read the notices.
      Noticed::EventJob.perform_later(event) if event
    end

    private

    # The saved notice event, or nil when nothing was sent.
    def deliver(broadcast)
      return cancel(broadcast) unless deliverable?(broadcast)

      people = broadcast.recipients.to_a
      event = broadcast.notifier.deliver(people, enqueue_job: false) if people.any?
      broadcast.update!(status: 'sent', sent_at: Time.current, recipient_count: people.size)
      Rails.logger.info("Broadcast #{broadcast.id} sent by #{broadcast.sent_by_id} to #{people.size} people")
      event if event&.persisted?
    end

    def deliverable?(broadcast)
      BroadcastSender.permitted?(broadcast.sent_by, broadcast) && broadcast.mailing_address
    end

    def cancel(broadcast)
      broadcast.update!(status: 'canceled')
      nil
    end
  end
end
