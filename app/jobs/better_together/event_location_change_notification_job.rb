# frozen_string_literal: true

module BetterTogether
  # Sends one "location changed" notice after an organizer has stopped changing an event's
  # location for COOLDOWN. Each change stamps a token and schedules this job; only the job
  # holding the latest token delivers. If the cache has no token (expired or a null store) the
  # job delivers rather than dropping the notice.
  class EventLocationChangeNotificationJob < ApplicationJob
    COOLDOWN = 15.minutes
    TOKEN_TTL = 1.hour

    queue_as :notifications

    discard_on ActiveJob::DeserializationError

    def self.token_key(event)
      "better_together/event_location_change/#{event.id}"
    end

    # Records the change and schedules delivery COOLDOWN from now.
    def self.schedule(event)
      token = SecureRandom.hex(8)
      Rails.cache.write(token_key(event), token, expires_in: TOKEN_TTL)
      set(wait: COOLDOWN).perform_later(event, token)
    end

    def perform(event, token)
      current = Rails.cache.read(self.class.token_key(event))
      return if current.present? && current != token

      Rails.cache.delete(self.class.token_key(event))
      return unless event.attendees.reload.any?

      BetterTogether::EventUpdateNotifier.with(event: event, changed_attributes: %w[location]).deliver_later
    end
  end
end
