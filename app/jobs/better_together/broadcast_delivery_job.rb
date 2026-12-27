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
      dispatch(broadcast, event) if event
    end

    private

    # If the notices cannot be queued for delivery, the send is undone so that a retry delivers them.
    # `ensure` rather than rescue: a worker shutting down interrupts with more than a StandardError.
    def dispatch(broadcast, event)
      queued = false
      Noticed::EventJob.perform_later(event)
      queued = true
    ensure
      undo(broadcast, event) unless queued
    end

    def undo(broadcast, event)
      broadcast.with_lock do
        event.destroy!
        broadcast.update!(status: 'sending', sent_at: nil, recipient_count: 0)
      end
    end

    # The saved notice event, or nil when nothing was sent.
    def deliver(broadcast)
      return cancel(broadcast) unless deliverable?(broadcast)

      people = audience(broadcast)
      event = broadcast.notifier.deliver(people, enqueue_job: false) if people.any?
      broadcast.update!(status: 'sent', sent_at: Time.current, recipient_count: people.size)
      Rails.logger.info("Broadcast #{broadcast.id} sent by #{broadcast.sent_by_id} to #{people.size} people")
      event if event&.persisted?
    end

    # Members who muted this community's announcements. The sender's count shows only the total delivered.
    def audience(broadcast)
      people = broadcast.recipients
      return people.to_a unless broadcast.community

      muted = BetterTogether::Follow.muted.where(platform_id: broadcast.platform_id).of(broadcast.community)
      people.where.not(id: muted.select(:person_id)).to_a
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
