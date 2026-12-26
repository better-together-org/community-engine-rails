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
          items: events.map { |event| event_to_json(event) }
        }.to_json
      end

      private

      def event_to_json(event)
        {
          kind: 'calendar#event',
          id: event.id,
          summary: event.name,
          description: event_description(event),
          start: event_datetime(event.starts_at, event.timezone),
          end: event_datetime(event.ends_at, event.timezone),
          creator: creator_json(event.creator),
          attendees: attendees_json(event),
          recurrence: recurrence_rules(event)
        }.compact
      end

      def event_description(event)
        return nil unless event.description.present?

        event.description.to_plain_text
      end

      def event_datetime(datetime, timezone)
        return nil unless datetime

        {
          dateTime: datetime.iso8601,
          timeZone: timezone || 'UTC'
        }
      end

      def creator_json(creator)
        return nil unless creator

        person_json(creator)
      end

      # An address goes only to its owner; where names are protected, the name follows that rule too.
      def person_json(person)
        return { email: own_email(person), displayName: person.name }.compact unless BetterTogether::PersonIdentity.protection_on?

        identity = BetterTogether::PersonIdentity.new(person, viewer: @viewer, member: viewer_member?)

        { email: own_email(person), displayName: identity.name }.compact
      end

      def viewer_member?
        return @viewer_member if defined?(@viewer_member)

        @viewer_member = BetterTogether::PersonIdentity.member?(@viewer)
      end

      def attendees_json(event)
        return nil if event.event_attendances.empty?

        event.event_attendances.includes(person: :user).map do |attendance|
          person_json(attendance.person).merge(responseStatus: attendance_status(attendance.status))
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
