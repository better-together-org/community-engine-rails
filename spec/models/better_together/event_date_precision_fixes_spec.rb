# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Event, 'untimed event behaviour' do # rubocop:disable RSpec/DescribeMethod, RSpec/SpecFilePathFormat
  def event(precision)
    create(:better_together_event, date_precision: precision, timezone: 'America/St_Johns', duration_minutes: nil,
                                   starts_at: 1.month.from_now, ends_at: nil)
  end

  it 'keeps start plus duration on the last day' do
    record = event('day')

    expect((record.starts_at + record.duration_minutes.minutes).in_time_zone(record.timezone).to_date)
      .to eq(record.starts_at.in_time_zone(record.timezone).to_date)
  end

  it 'reminds of a day event once, at nine the day before, and never of a year event' do
    day = event('day')

    expect(day.reminder_time('24_hours').strftime('%H:%M')).to eq('09:00')
    expect(day.reminder_time('1_hour')).to be_nil
    expect(event('year').reminder_time('24_hours')).to be_nil
  end

  it 'gives a readable current menu item text when a theme chooses none' do
    css = BetterTogether::PlatformThemeConfig.new('nav_active_bg' => '#ffe9a8').to_css

    expect(css).to include('--bts-nav-active-text: #000000;')
  end
end
