# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Event, 'date precision' do # rubocop:disable RSpec/DescribeMethod
  let(:zone) { 'America/St_Johns' }

  def event(precision, starts, ends = nil)
    create(:better_together_event, date_precision: precision, timezone: zone, duration_minutes: nil,
                                   starts_at: starts && ActiveSupport::TimeZone[zone].parse(starts),
                                   ends_at: ends && ActiveSupport::TimeZone[zone].parse(ends))
  end

  it 'keeps clock times by default' do
    record = event('time', '2026-10-02 09:00', '2026-10-02 11:00')

    expect(record).to be_timed
    expect(record.local_starts_at.hour).to eq(9)
  end

  it 'runs a day event from the start of the first day to the end of the last' do
    record = event('day', '2026-10-02', '2026-10-04')

    expect(record.local_starts_at.strftime('%F %T')).to eq('2026-10-02 00:00:00')
    expect(record.local_ends_at.strftime('%F %T')).to eq('2026-10-04 23:59:59')
  end

  it 'is not past on its last day' do
    today = Time.current.in_time_zone(zone).to_date.iso8601
    record = event('day', today, today)

    expect(record).not_to be_past
    expect(described_class.past).not_to include(record)
  end

  it 'covers the whole year for a year event' do
    record = event('year', '2009-06-15')

    expect(record.local_starts_at.to_date).to eq(Date.new(2009, 1, 1))
    expect(record.local_ends_at.to_date).to eq(Date.new(2009, 12, 31))
    expect(record.dates_label).to eq('2009')
    expect(record.machine_date(record.starts_at)).to eq('2009')
  end

  {
    %w[2026-10-02 2026-10-02] => 'October 2, 2026',
    %w[2026-10-02 2026-10-04] => 'October 2-4, 2026',
    %w[2023-09-29 2023-10-01] => 'September 29 to October 1, 2023',
    %w[2025-12-31 2026-01-01] => 'December 31, 2025 to January 1, 2026'
  }.each do |(from, to), label|
    it "labels #{from} to #{to} as #{label}" do
      expect(event('day', from, to).dates_label).to eq(label)
    end
  end

  it 'refuses a repeating year event' do
    record = event('time', '2026-10-02 09:00')
    create(:recurrence, schedulable: record)
    record.reload.date_precision = 'year'

    expect(record).not_to be_valid
    expect(record.errors[:date_precision]).to be_present
  end

  it 'schedules no reminders for a year event' do
    record = event('year', 1.year.from_now.to_date.iso8601)
    create(:event_attendance, event: record, person: create(:person), status: 'going')

    expect(record.requires_reminder_scheduling?).to be(false)
  end

  describe 'calendar export' do
    it 'writes day events as dates, ending the day after the last one' do
      ics = BetterTogether::Ics::Generator.new(event('day', '2026-10-02', '2026-10-04')).generate

      expect(ics).to include('DTSTART;VALUE=DATE:20261002', 'DTEND;VALUE=DATE:20261005')
    end

    it 'leaves year events out' do
      record = event('year', '2009-01-01')

      expect(BetterTogether::Ics::Generator.new(record).generate).not_to include('BEGIN:VEVENT')
      expect(JSON.parse(BetterTogether::CalendarExport::GoogleCalendarJson.new([record]).generate)['items']).to be_empty
      expect(described_class.calendar_exportable).not_to include(record)
    end

    it 'gives Google all-day dates' do
      json = BetterTogether::CalendarExport::GoogleCalendarJson.new([event('day', '2026-10-02', '2026-10-04')]).generate

      expect(JSON.parse(json)['items'].first).to include('start' => { 'date' => '2026-10-02' },
                                                         'end' => { 'date' => '2026-10-05' })
    end
  end
end
