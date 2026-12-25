# frozen_string_literal: true

module BetterTogether
  # An event can be dated to a clock time, to whole days, or only to a year. Day and year events are stored from the
  # start of the first day or year to the end of the last one, so they stay current until that day or year is over.
  module EventDatePrecision
    extend ActiveSupport::Concern

    DATE_PRECISIONS = { time: 'time', day: 'day', year: 'year' }.freeze

    included do
      # Declared so the model loads before the column exists (from-scratch migration runs).
      attribute :date_precision, :string, default: 'time'
      enum :date_precision, DATE_PRECISIONS, prefix: :dated_to, validate: true

      validate :year_dated_events_do_not_repeat

      # Before the duration callbacks, which only fill in what is still blank.
      before_validation :align_to_date_precision

      scope :calendar_exportable, -> { where.not(date_precision: 'year') }
    end

    # True when a clock time means something for this event.
    def timed? = !(dated_to_day? || dated_to_year?)

    # The date as people read it: "October 2-4, 2026" for day events, "2009" for year events, else date and time.
    def dates_label(starts: starts_at, ends: ends_at)
      return if starts.blank?
      return I18n.l(starts, format: :long) if timed?

      first = local_date(starts)
      last = [ends && local_date(ends), first].compact.max
      return year_label(first, last) if dated_to_year?

      day_label(first, last)
    end

    # When a reminder of this kind is due, or nil when it would make no sense. Day events get one, at 9:00 the day
    # before; year events have no date to count down to.
    def reminder_time(type)
      return if starts_at.blank? || dated_to_year?

      local = starts_at.in_time_zone(timezone)
      return (type == '24_hours' ? local - 15.hours : nil) if dated_to_day?

      { '24_hours' => local - 24.hours, '1_hour' => local - 1.hour, 'start_time' => local }[type]
    end

    # What schema.org and similar formats want: a full time, a date, or a year.
    def machine_date(value)
      return if value.blank?
      return value.iso8601 if timed?

      dated_to_year? ? local_date(value).year.to_s : local_date(value).iso8601
    end

    private

    def local_date(value)
      value.in_time_zone(ActiveSupport::TimeZone[timezone.to_s] || Time.zone).to_date
    end

    def year_label(first, last)
      return first.year.to_s if first.year == last.year

      I18n.t('better_together.events.dates.range', from: first.year, to: last.year)
    end

    def day_label(first, last)
      return full_date(first) if first == last
      return same_month_label(first, last) if first.beginning_of_month == last.beginning_of_month

      from = first.year == last.year ? short_date(first) : full_date(first)
      I18n.t('better_together.events.dates.range', from:, to: full_date(last))
    end

    def same_month_label(first, last)
      I18n.t('better_together.events.dates.same_month',
             month: I18n.l(first, format: '%B'), first: first.day, last: last.day, year: first.year)
    end

    def short_date(date) = I18n.l(date, format: I18n.t('better_together.events.dates.day_without_year'))

    def full_date(date) = I18n.l(date, format: I18n.t('better_together.events.dates.day'))

    def align_to_date_precision
      return unless starts_at && (dated_to_day? || dated_to_year?)

      self.starts_at, self.ends_at = whole_period(dated_to_year? ? :year : :day)
      # Rounded down so start plus duration stays on the last day, which recurring events rely on.
      self.duration_minutes = ((ends_at - starts_at) / 60.0).floor
    end

    def whole_period(period)
      zone = ActiveSupport::TimeZone[timezone.to_s] || Time.zone
      first = written_in(zone, :starts_at)
      last = [written_in(zone, :ends_at), first].compact.max
      [first.public_send("beginning_of_#{period}"), last.public_send("end_of_#{period}").change(usec: 0)]
    end

    # A bare date ("2024-10-04") means that day where the event is, not midnight UTC.
    def written_in(zone, attribute)
      raw = public_send("#{attribute}_before_type_cast")
      return zone.parse(raw.to_s) if raw.to_s.match?(/\A\d{4}-\d{2}-\d{2}\z/)

      public_send(attribute)&.in_time_zone(zone)
    end

    def year_dated_events_do_not_repeat
      return unless dated_to_year? && recurring?

      errors.add(:date_precision, :year_cannot_repeat)
    end
  end
end
