# frozen_string_literal: true

module BetterTogether
  # View helpers for events
  # rubocop:disable-next Metrics/ModuleLength
  module EventsHelper
    # Return hosts for an event that the current user is authorized to view.
    # Keeps view markup small and centralizes the policy logic for testing.
    def visible_event_hosts(event)
      return [] unless event.respond_to?(:event_hosts)

      event.event_hosts.map { |eh| eh.host if policy(eh.host).show? }.compact
    end

    # Cache key for the event card fragment. The card draws each host's name and avatar, so the key carries the
    # hosts' versions: editing a host (name, profile image) or changing who hosts refreshes the card without the
    # event being saved. next_occurrence_at is refreshed with update_column, which does not touch updated_at.
    # A session's card also names its series (when show_series), so the series' version is part of the key.
    # The event's main page, when this viewer may read it; the card and the event page link to it.
    def event_main_page(event)
      page = event.main_page
      page if page && policy(page).show?
    end

    # Where an event's card leads: the main page's public address, else the event itself.
    def event_card_target(event)
      page = event_main_page(event)
      page ? better_together.render_page_path(page.slug) : event.becomes(event.class.base_class)
    end

    # Pages the editor may choose from: those on the event's platform that they can see.
    def event_main_page_options(event)
      pages = selectable_main_pages(event)
      options = pages.map { |page| ["#{page.title} (#{page.slug})", page.id] }.sort_by { |title, _id| title.downcase }
      options + hidden_main_page_option(event)
    end

    def selectable_main_pages(event)
      platform_id = event.platform_id || Current.platform&.id
      pages = policy_scope(BetterTogether::Page).where(platform_id:).includes(:string_translations).to_a
      pages | [event_main_page(event)].compact
    end

    # A chosen page this editor cannot see stays selected, so saving keeps it, but is not named.
    def hidden_main_page_option(event)
      return [] unless event.main_page && !event_main_page(event)

      [[t('better_together.events.labels.hidden_main_page'), event.main_page_id]]
    end

    def event_card_cache_key(event, show_series: true, options: {})
      host_versions = event.event_hosts.map { |event_host| event_host.host&.cache_key_with_version }
      [event.cache_key_with_version, event.next_occurrence_at, host_versions, show_series,
       event.parent_series&.cache_key_with_version,
       event_main_page(event)&.cache_key_with_version, options]
    end

    # Intelligently displays event time based on duration and date span
    #
    # Rules:
    # - Under 1 hour: "Sept 4, 2:00 PM (30 minutes)" or "Sept 4, 2025 2:00 PM (30 minutes)" if not current year
    # - 1-5 hours (same day): "Sept 4, 2:00 PM (3 hours)" or "Sept 4, 2025 2:00 PM (3 hours)" if not current year
    # - Same day, over 5 hours: "Sept 4, 2:00 PM - 8:00 PM" or "Sept 4, 2025 2:00 PM - 8:00 PM" if not current year
    # rubocop:todo Layout/LineLength
    # - Different days: "Sept 4, 2:00 PM - Sept 5, 10:00 AM" or "Sept 4, 2025 2:00 PM - Sept 5, 2025 10:00 AM" if not current year
    # rubocop:enable Layout/LineLength
    #
    # @param event [Event] The event object with starts_at and ends_at
    # @param start_time [Time, nil] Override for event.starts_at — pass a
    #   recurring event's (override-aware) next_occurrence_at here so cards
    #   never show the stale original starts_at alongside a "Repeats" badge.
    # @param end_time [Time, nil] Override for event.ends_at, paired with start_time:
    # @return [String] Formatted time display
    # rubocop:todo Metrics/PerceivedComplexity
    # rubocop:todo Metrics/MethodLength
    # rubocop:todo-next Metrics/AbcSize
    def display_event_time(event, start_time: nil, end_time: nil) # rubocop:todo Metrics/CyclomaticComplexity, Metrics/AbcSize, Metrics/MethodLength, Metrics/PerceivedComplexity
      raw_start = start_time || event&.starts_at
      return '' unless raw_start
      return event.dates_label(starts: raw_start, ends: end_time || event.ends_at) unless event.timed?

      # Convert times to event timezone for display
      event_tz = ActiveSupport::TimeZone[event.timezone] || Time.zone
      start_time = raw_start.in_time_zone(event_tz)
      end_time = (end_time || event.ends_at)&.in_time_zone(event_tz)
      current_year = Time.current.year

      # Determine format based on whether year differs from current
      start_format = start_time.year == current_year ? :event_date_time : :event_date_time_with_year
      time_only_format = :time_only
      time_only_with_year_format = :time_only_with_year

      # No end time
      return l(start_time, format: start_format) unless end_time

      duration_minutes = ((end_time - start_time) / 60).round
      duration_hours = duration_minutes / 60.0
      same_day = start_time.to_date == end_time.to_date

      if duration_minutes < 60
        # Under 1 hour: show minutes
        "#{l(start_time, format: start_format)} (#{duration_minutes} #{t('better_together.events.time.minutes')})"
      elsif duration_hours <= 5 && same_day
        # 1-5 hours, same day: show hours
        # rubocop:todo-next Layout/LineLength
        hours_text = duration_hours == 1 ? t('better_together.events.time.hour') : t('better_together.events.time.hours')
        "#{l(start_time, format: start_format)} (#{duration_hours.to_i} #{hours_text})"
      elsif same_day
        # Same day, over 5 hours: show start and end times
        # If start and end are different years, show year for both
        end_time_format = if start_time.year == end_time.year
                            current_year == end_time.year ? time_only_format : time_only_with_year_format
                          else
                            time_only_with_year_format
                          end
        "#{l(start_time, format: start_format)} - #{l(end_time, format: end_time_format)}"
      else
        # Different days: show full dates for both
        # If start and end are different years, show year for both
        end_format = if start_time.year == end_time.year
                       current_year == end_time.year ? :event_date_time : :event_date_time_with_year
                     else
                       :event_date_time_with_year
                     end
        "#{l(start_time, format: start_format)} - #{l(end_time, format: end_format)}"
      end
    end
    # rubocop:enable Metrics/MethodLength
    # rubocop:enable Metrics/PerceivedComplexity

    # Display timezone badge with optional offset
    # @param event [Event] The event with timezone
    # @param show_offset [Boolean] Whether to show GMT offset
    # @return [String] HTML badge with timezone info
    def event_timezone_badge(event, show_offset: true)
      return '' unless event&.timezone && event.timed?

      tz = ActiveSupport::TimeZone[event.timezone]
      return '' unless tz

      timezone_name = display_timezone_name_for(event.timezone)
      offset_text = show_offset ? " (GMT#{tz.formatted_offset})" : ''

      content_tag(:span, class: 'badge bg-secondary ms-2') do
        "#{timezone_name}#{offset_text}"
      end
    end

    # Find Rails timezone name from IANA identifier
    # @param iana_identifier [String] IANA timezone identifier
    # @return [String] Rails timezone name or IANA identifier if not found
    def rails_timezone_name_for(iana_identifier)
      rails_tz = ActiveSupport::TimeZone.all.find { |z| z.tzinfo.identifier == iana_identifier }
      rails_tz&.name
    end

    def display_timezone_name_for(iana_identifier)
      return '' if iana_identifier.blank?

      rails_name = rails_timezone_name_for(iana_identifier)
      return rails_name if rails_name.present?

      return iana_identifier if iana_identifier == 'UTC'

      iana_identifier.split('/').last.to_s.tr('_', ' ')
    end

    # Display time in viewer's timezone if different from event timezone
    # @param event [Event] The event
    # @param person [Person] The current viewer
    # @return [String] Conversion message or empty string
    def viewer_timezone_conversion(event, person = nil)
      return '' unless event&.timed? && person&.time_zone

      viewer_tz = ActiveSupport::TimeZone[person.time_zone] unless [nil, person.time_zone].include?(event.timezone)
      return '' unless viewer_tz

      start_in_viewer_tz = event.starts_at.in_time_zone(viewer_tz)

      content_tag(:div, class: 'text-muted small mt-1') do
        "#{l(start_in_viewer_tz, format: :time_only)} #{viewer_tz.tzinfo.abbreviation} (Your Time)"
      end
    end

    # Display event hosts with avatars and names
    # @param event [Event] The event object
    # @param max_avatars [Integer] Maximum number of avatars to show
    # @return [String] HTML for hosts display or empty string
    # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength
    def event_hosts_display(event, max_avatars: 3)
      hosts = visible_event_hosts(event)
      return '' if hosts.empty?

      content_tag(:div, class: 'event-hosts card-text text-muted mt-2') do
        concat(content_tag(:i, '', class: 'fas fa-user me-2 icon-above-stretched-link', 'aria-hidden': 'true', 'data-bs-toggle': 'tooltip',
                                   title: t('better_together.events.hosted_by')))
        concat(
          content_tag(:span, class: 'd-inline-flex align-items-center flex-wrap gap-2') do
            hosts.take(max_avatars).each do |host|
              concat(render('better_together/events/host', host: host, size: 24, show_name: false))
            end
            concat(
              content_tag(:span, class: 'small') do
                # Each avatar link already names its host, so the written list is for sighted readers only.
                names = content_tag(:span, hosts.take(max_avatars).map(&:name).join(', '), 'aria-hidden': 'true')
                overflow = hosts.count > max_avatars ? " + #{hosts.count - max_avatars} more" : ''
                safe_join([names, overflow])
              end
            )
          end
        )
      end
    end

    # Returns the appropriate Font Awesome icon class for a host type
    # @param host_type_key [String] The underscored host type (e.g., 'person', 'community')
    # @return [String] Font Awesome icon class
    def host_type_icon(host_type_key)
      case host_type_key
      when 'better_together/person'
        'fas fa-user'
      when 'better_together/community'
        'fas fa-users'
      when 'better_together/organization'
        'fas fa-building'
      when 'better_together/venue'
        'fas fa-map-marker-alt'
      else
        'fas fa-star'
      end
    end

    # Returns the appropriate Bootstrap color class for a host type badge
    # @param host_type_key [String] The underscored host type (e.g., 'person', 'community')
    # @return [String] Bootstrap color class (without 'bg-' prefix)
    def host_type_badge_color(host_type_key)
      case host_type_key
      when 'better_together/person'
        'info'
      when 'better_together/community'
        'success'
      when 'better_together/organization'
        'primary'
      when 'better_together/venue'
        'warning'
      else
        'secondary'
      end
    end

    # Returns the datetime value for form fields in the event's timezone
    # This ensures the form displays times in the event's local timezone
    # Format: YYYY-MM-DDTHH:MM (HTML5 datetime-local format)
    #
    # @param event [Event] The event object
    # @param field [Symbol] :starts_at or :ends_at
    # @return [String, nil] Formatted datetime string or nil
    def event_datetime_field_value(event, field)
      datetime = event.public_send(field)
      return nil unless datetime.present?

      # Get timezone or default to UTC
      event_timezone = event.timezone.presence || 'UTC'

      # Validate timezone before using it
      begin
        Time.find_zone!(event_timezone)
      rescue ArgumentError, TZInfo::InvalidTimezoneIdentifier
        # If timezone is invalid, fall back to UTC
        event_timezone = 'UTC'
      end

      # Convert to event timezone and format for datetime-local input
      datetime.in_time_zone(event_timezone).strftime('%Y-%m-%dT%H:%M')
    end
  end
end
