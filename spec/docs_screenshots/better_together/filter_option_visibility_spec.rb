# frozen_string_literal: true

require 'rails_helper'

# The capture examples assert inside their blocks.
# rubocop:disable-next RSpec/NoExpectationExample
RSpec.describe 'Documentation screenshots for filter option visibility', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let!(:host_platform) do
    configure_host_platform.tap do |platform|
      platform.update!(privacy: 'public', requires_invitation: false, allow_membership_requests: false)
    end
  end
  let(:member) { find_or_create_test_user('user@example.test', 'SecureTest123!@#', :user) }
  let(:calendar) { create(:better_together_calendar, name: 'Harbour Events', creator: member.person) }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after { Current.platform = nil }

  def capture(slug, flow:, callouts:, &)
    BetterTogether::CapybaraScreenshotEngine.capture(
      slug,
      device: :both,
      metadata: { locale: I18n.default_locale, role: flow, feature_set: 'filter_option_visibility', flow:,
                  source_spec: self.class.metadata[:file_path] },
      callouts:, &
    )
  end

  def create_posts
    { 'Avery Publisher' => 1.day.ago, 'Robin Drafter' => nil }.each do |name, published_at|
      author = create(:better_together_person, name:, privacy: published_at ? 'public' : 'private')
      create(:better_together_post, title: "A post by #{name}", author:, platform: host_platform,
                                    privacy: 'public', published_at:)
    end
  end

  def open_author_filter
    visit better_together.posts_path(locale: I18n.default_locale)
    find('#posts-filter-toggle').click if has_css?('#posts-filter-toggle', visible: true)
    field = find('#posts-author-ids', visible: :all).find(:xpath, '..')
    scroll_to(field, align: :center)
    field.find('.ss-main').click
    expect(page).to have_css('.ss-content .ss-option', text: 'Avery Publisher')
  end

  def add_events_to_calendar
    { 'Open Gathering' => 'public', 'Closed Planning' => 'private' }.each do |name, privacy|
      event = create(:better_together_event, :upcoming, name:, privacy:, platform: host_platform)
      BetterTogether::CalendarEntry.create!(calendar:, event:, starts_at: event.starts_at, ends_at: event.ends_at,
                                            duration_minutes: 60)
    end
  end

  def show_calendar
    capybara_sign_in_user(member.email, 'SecureTest123!@#')
    visit better_together.calendar_path(calendar, locale: I18n.default_locale)
    scroll_to(find_by_id('calendar-event-lists'), align: :center)
    expect(page).to have_text('Open Gathering')
  end

  it 'captures the post author filter as a visitor' do
    create_posts
    callouts = [{ id: 'authors', selector: '.ss-content', title: 'Author filter',
                  bullets: ['Lists authors of posts you can see.'] }]
    capture('posts_author_filter_visibility', flow: 'visitor', callouts:) { open_author_filter }
  end

  it 'captures the plain post author filter' do
    create_posts
    capture('posts_author_filter_visibility_plain', flow: 'visitor', callouts: []) { open_author_filter }
  end

  it 'captures a calendar as a member' do
    add_events_to_calendar
    callouts = [{ id: 'events', selector: '#calendar-upcoming-events', title: 'Upcoming events',
                  bullets: ['Lists events you can open.'] }]
    capture('calendar_event_visibility', flow: 'member', callouts:) { show_calendar }
  end

  it 'captures the plain calendar' do
    add_events_to_calendar
    capture('calendar_event_visibility_plain', flow: 'member', callouts: []) { show_calendar }
  end

  it 'keeps the filtered surfaces accessible', :accessibility do
    create_posts
    open_author_filter
    expect(page).to be_axe_clean.within('#posts-filter-sidebar').excluding('.ss-main')
                                .according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)

    add_events_to_calendar
    show_calendar
    expect(page).to be_axe_clean.within('#calendar-event-lists')
                                .according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end
end
