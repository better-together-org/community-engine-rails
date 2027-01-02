# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Documentation screenshots for date-only and year-only events', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers
  include ActionView::RecordIdentifier

  let!(:organizer) { find_or_create_test_user('organizer@example.test', 'SecureTest123!@#', :user) }
  let(:host_platform) do
    configure_host_platform.tap do |platform|
      platform.update!(privacy: 'public', requires_invitation: false, allow_membership_requests: false)
    end
  end
  let!(:event) do
    create(:better_together_event, name: 'Autumn gathering', platform: host_platform, creator: organizer.person,
                                   privacy: 'public', date_precision: 'day', timezone: 'America/St_Johns',
                                   duration_minutes: nil, starts_at: Time.zone.local(2026, 10, 2, 12),
                                   ends_at: Time.zone.local(2026, 10, 4, 12))
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after { Current.platform = nil }

  def open_form # rubocop:disable Metrics/AbcSize
    capybara_sign_in_user(organizer.email, 'SecureTest123!@#')
    visit better_together.edit_event_path(event, locale: I18n.default_locale)
    find('#event-time-and-place-tab').click
    expect(page).to have_css('#event-time-and-place.show.active #event_date_precision')
    page.execute_script("document.getElementById('event-time-and-place').classList.remove('fade')")
    scroll_to(find('#event-date-precision', visible: :all), align: :center)
    expect(page).to have_select('event_date_precision', selected: 'Date only')
  end

  def open_event
    capybara_sign_in_user(organizer.email, 'SecureTest123!@#')
    visit better_together.event_path(event, locale: I18n.default_locale)
    dates = find('.event-info-container .event-datetime')
    expect(dates).to have_text('October 2-4, 2026')
    expect(dates).to have_no_text(/\d:\d\d|GMT/)
  end

  def shoot(name, flow, selector, title, text, &)
    metadata = { locale: I18n.default_locale, role: 'event_organizer', feature_set: 'event_date_precision', flow:,
                 source_spec: self.class.metadata[:file_path] }
    BetterTogether::CapybaraScreenshotEngine.capture(
      name, device: :both, metadata:, callouts: [{ id: flow, selector:, title:, bullets: [text] }],
            narrative: { title:, audience: %w[organizer developer], journey_step: text,
                         callouts: [{ id: flow, title:, description: text }],
                         accessibility_notes: 'The choice is a labelled select with a hint.' }, &
    )
    BetterTogether::CapybaraScreenshotEngine.capture("#{name}_plain", device: :both, metadata:, &)
  end

  it 'captures the form choice' do # rubocop:disable RSpec/NoExpectationExample
    shoot('event_date_precision_form', 'date_choice', '#event-date-precision', 'How the date is shown',
          'Choose date and time, date only, or year only.') { open_form }
  end

  it 'captures a date-only event' do # rubocop:disable RSpec/NoExpectationExample
    shoot('event_date_precision_show', 'day_event', '.event-info-container .event-datetime', 'A date-only event',
          'The dates appear without clock times or a time zone.') { open_event }
  end
end
