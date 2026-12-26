# frozen_string_literal: true

require 'rails_helper'

# DOM contract for how an event's date is chosen and shown.
# Identifiers are targeted by spec/docs_screenshots/better_together/event_date_precision_spec.rb.
RSpec.describe 'Event date precision DOM contract', :as_user, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:manager) { BetterTogether::User.find_by(email: 'user@example.test').person }

  def event(precision, starts_at)
    create(:better_together_event, platform:, creator: manager, privacy: 'public', date_precision: precision,
                                   timezone: 'America/St_Johns', duration_minutes: nil, starts_at:, ends_at: nil)
  end

  def page_for(record)
    get "/#{I18n.default_locale}/events/#{record.slug}"
    Nokogiri::HTML(response.body)
  end

  it 'offers the three ways of showing a date on the event form' do
    get "/#{I18n.default_locale}/events/#{event('time', 1.week.from_now).slug}/edit"

    options = Nokogiri::HTML(response.body).css('#event-date-precision select#event_date_precision option')
    expect(options.map { |option| option['value'] }).to eq(%w[time day year])
  end

  it 'shows a day event without a time or time zone' do
    page = page_for(event('day', Time.zone.local(2024, 10, 4, 12)))

    expect(page.text).to include('October 4, 2024')
    expect(page.text).not_to include('12:00 AM', '(GMT')
    expect(page.at_css("a[href*='/ics']")).to be_present
  end

  it 'shows a year event as the year, with no calendar download' do
    page = page_for(event('year', Time.zone.local(2009, 6, 1)))

    expect(page.text).to include('2009')
    expect(page.text).not_to include('January 1', 'Jan 1')
    expect(page.at_css("a[href*='/ics']")).to be_nil
    expect(page.css('script[type="application/ld+json"]').text).to include('"startDate":"2009"')
  end
end
