# frozen_string_literal: true

module BetterTogether
  module CalendarExport
    # Service for exporting Better Together events to Google Calendar API v3 JSON format
    class GoogleCalendarJson
      attr_reader :events

      # +viewer+ is the person downloading: only their own address is ever included.
      def initialize(events, viewer: nil)
        @events = Array.wrap(events)
        @viewer = viewer
      end

      def generate
        {
          kind: 'calendar#events',
          summary: 'Better Together Events',
          items: events.reject(&:dated_to_year?).map { |event| event_to_json(event) }
        }.to_json
      end

      private

      def event_to_json(event)
        {
          kind: 'calendar#event',
          id: event.id,
          summary: event.name,
          description: event_description(event),
          start: event_datetime(event, event.starts_at),
          end: event_datetime(event, event.ends_at, days_after: 1),
          creator: creator_json(event.creator),
          attendees: attendees_json(event),
          recurrence: recurrence_rules(event)
        }.compact
      end

      def event_description(event)
        return nil unless event.description.present?

        event.description.to_plain_text
      end

      # All-day events carry dates only, and Google's end date is the day after the last one.
      def event_datetime(event, datetime, days_after: 0)
        return nil unless datetime

        zone = event.timezone || 'UTC'
        return { date: (datetime.in_time_zone(zone).to_date + days_after).iso8601 } unless event.timed?

        { dateTime: datetime.iso8601, timeZone: zone }
      end

      def creator_json(creator)
        return nil unless creator

        {
          email: own_email(creator),
          displayName: creator.name
        }.compact
      end

      def attendees_json(event)
        return nil if event.event_attendances.empty?

        event.event_attendances.includes(:person).map do |attendance|
          {
            email: own_email(attendance.person),
            displayName: attendance.person.name,
            responseStatus: attendance_status(attendance.status)
          }.compact
        end
      end

      def own_email(person)
        person.email if @viewer && person == @viewer
      end

      def attendance_status(status)
        case status
        when 'going' then 'accepted'
        when 'interested' then 'tentative'
        else 'needsAction'
        end
      end

      def recurrence_rules(event)
        return nil unless event.recurrence&.schedule

        # Extract RRULE from the IceCube schedule
        # schedule.to_ical returns the full RRULE string
        [event.recurrence.schedule.to_ical]
      end
    end
  end
end
