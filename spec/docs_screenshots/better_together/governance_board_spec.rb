# frozen_string_literal: true

require 'rails_helper'

# Capture command (run from repo root):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/governance_board_spec.rb'
# The screenshot engine asserts inside each capture block.
# rubocop:disable-next RSpec/NoExpectationExample
RSpec.describe 'Documentation screenshots for the Board tab', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let(:host_platform) do
    configure_host_platform.tap { |platform| platform.update!(privacy: 'public', host_url: 'http://www.example.com') }
  end
  let(:manager) { find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager) }
  let(:board) do
    community = create(:community, name: 'Board of Directors', privacy: 'public', creator: manager.person,
                                   description: 'The elected board of the society.')
    community.becomes!(BetterTogether::GoverningBody).tap(&:save!)
  end

  def seat(name, role, **attributes)
    membership = create(:better_together_person_community_membership,
                        joinable: board, member: create(:better_together_person, name:, privacy: 'public'),
                        role: BetterTogether::Role.find_default(role, platform: host_platform),
                        starts_at: Time.utc(2025, 3, 1, 12), **attributes)
    create(:better_together_governance_mandate, membership:, listed: true, kind: 'elected')
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    BetterTogether::AccessControlBuilder.seed_data(platform: host_platform)
    # Communities survive the database cleanup, so earlier examples' boards would fill the footer.
    BetterTogether::GoverningBody.destroy_all
    seat('Ada Penney', 'governing_body_president')
    seat('Ben Osmond', 'governing_body_treasurer')
    seat('Cleo Hynes', 'governing_body_director')
    seat('Dev Sandhu', 'governing_body_secretary', status: 'ended', ends_at: Time.utc(2026, 3, 1, 12))
  end

  after { Current.platform = nil }

  def metadata(flow)
    { locale:, role: 'platform_manager', feature_set: 'governance_board', flow:,
      source_spec: self.class.metadata[:file_path] }
  end

  # Waits for fades, smooth scrolling and images to finish, so that geometry matches the screenshot.
  def settle
    page.document.synchronize(10, errors: [Capybara::ExpectationNotMet]) do
      before = page.evaluate_script('window.scrollY')
      sleep 0.2
      still = page.evaluate_script(<<~JS, before)
        window.scrollY === arguments[0] && document.getAnimations().length === 0 &&
          [...document.images].every(i => i.loading === 'lazy' || i.complete)
      JS
      raise Capybara::ExpectationNotMet, 'page still moving or loading' unless still
    end
  end

  def scroll_to_top_of(selector)
    settle
    page.execute_script("document.querySelector(arguments[0]).scrollIntoView({ block: 'start', behavior: 'instant' })",
                        selector)
    settle
    top = page.evaluate_script('document.querySelector(arguments[0]).getBoundingClientRect().top', selector)
    expect(top).to be_between(-1, page.evaluate_script('window.innerHeight') / 2)
  end

  def expect_one_board_in_footer
    expect(page).to have_css('#footer-governing-bodies li', count: 1)
    settle
  end

  def visit_board
    capybara_login_as_platform_manager
    visit better_together.community_path(locale:, id: board.slug)
    find('#board-tab').click
    expect(page).to have_css('#board.active.show #board-current-table tbody tr', count: 3)
    expect_one_board_in_footer
  end

  it 'captures the roster' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'governance_board_roster', device: :both, metadata: metadata('roster'),
                                 callouts: [{ id: 'current', selector: '#board-current-table', title: 'Current board',
                                              bullets: ['Who holds each seat and office, and since when.'] }],
                                 narrative: {
                                   title: 'Board tab, current and past terms',
                                   audience: %w[community_organizer developer],
                                   journey_step: 'As a steward, I see who is on the board.',
                                   callouts: [{ id: 'current', title: 'Current board', description: 'Past terms follow.' }],
                                   accessibility_notes: 'Each table has column headers and a row header per person.'
                                 }
    ) { visit_board }
  end

  it 'captures the plain roster' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'governance_board_roster_plain', device: :both, metadata: metadata('roster_plain')
    ) { visit_board }
  end

  def visit_service(person)
    capybara_login_as_platform_manager
    visit better_together.person_path(locale:, id: person.slug)
    find('#service-tab').click
    expect(page).to have_css('#service.active.show #person-service-table', text: 'Board of Directors')
    expect_one_board_in_footer
    scroll_to_top_of('#profileTabs')
  end

  def president = BetterTogether::Governance::Roster.current(board).first.member

  it 'captures plain board service on a profile' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'governance_board_profile_service_plain', device: :both, metadata: metadata('profile_service_plain')
    ) { visit_service(president) }
  end

  it 'captures board service on a profile' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'governance_board_profile_service', device: :both, metadata: metadata('profile_service'),
                                          callouts: [{ id: 'service', selector: '#person-service-table', title: 'Board service',
                                                       bullets: ['Each seat or office held, on which body, and when.'] }],
                                          narrative: {
                                            title: 'Board service on a profile',
                                            audience: %w[community_member developer],
                                            journey_step: 'As a platform manager, I see what a director has served as.',
                                            callouts: [{ id: 'service', title: 'Board service', description: 'Listed terms.' }],
                                            accessibility_notes: 'The table has column headers and a row header per term.'
                                          }
    ) { visit_service(president) }
  end

  it 'captures the form that records a term' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'governance_board_record_term', device: :both, metadata: metadata('record_term'),
                                      callouts: [{ id: 'form', selector: '#board-record-term', title: 'Record a term',
                                                   bullets: ['An office, how it is held and how exact the dates are.'] }],
                                      narrative: {
                                        title: 'Board tab, recording a term',
                                        audience: %w[community_organizer developer],
                                        journey_step: 'As a records keeper, I add a director or a past term.',
                                        callouts: [{ id: 'form', title: 'Record a term', description: 'Past terms email nobody.' }],
                                        accessibility_notes: 'Every control has a visible label.'
                                      }
    ) { visit_record_term }
  end

  def visit_record_term
    visit_board
    scroll_to_top_of('#board-record-term')
  end

  # The capture block runs once per device, so the meeting is recorded only the first time.
  def record_meeting
    return if BetterTogether::GovernanceMeeting.exists?(body_id: board.id)

    minutes = create(:better_together_page, platform: host_platform, title: 'Annual meeting minutes', privacy: 'public')
    event = create(:better_together_event, platform: host_platform, name: 'Annual general meeting', privacy: 'public',
                                           starts_at: Time.utc(2026, 3, 7, 18), ends_at: Time.utc(2026, 3, 7, 20))
    create(:better_together_governance_meeting, body: board, event:, kind: 'annual', attendance_count: 34,
                                                quorum_required: 20, notice_sent_on: Date.new(2026, 2, 14),
                                                minutes_page: minutes)
  end

  def visit_meetings
    record_meeting
    visit_board
    expect(page).to have_css('#board-meetings-list .board-meeting', text: 'Annual meeting minutes')
    scroll_to_top_of('#board-meetings')
  end

  def capture_meetings(name, **)
    BetterTogether::CapybaraScreenshotEngine.capture(name, device: :both, metadata: metadata(name), **) do
      visit_meetings
    end
  end

  it('captures plain meetings') { capture_meetings('governance_board_meetings_plain') }

  it 'captures meetings' do
    capture_meetings('governance_board_meetings',
                     callouts: [{ id: 'meetings', selector: '#board-meetings-list', title: 'Meetings',
                                  bullets: ['Notice, head count against quorum, and minutes.'] }],
                     narrative: {
                       title: 'Board tab, meetings',
                       audience: %w[community_organizer developer],
                       journey_step: 'As a records keeper, I record an annual general meeting.',
                       callouts: [{ id: 'meetings', title: 'Meetings', description: 'Only records keepers see them.' }],
                       accessibility_notes: 'Each meeting has a heading and labelled details.'
                     })
  end

  def visit_past_boards
    record_meeting
    visit_board
    find('.board-past-year summary').click
    expect(page).to have_css('.board-past-year[open] tbody tr', minimum: 1)
    scroll_to_top_of('#board-past-heading')
  end

  def capture_past_boards(name, **)
    BetterTogether::CapybaraScreenshotEngine.capture(name, device: :both, metadata: metadata(name), **) do
      visit_past_boards
    end
  end

  it('captures plain past boards') { capture_past_boards('governance_board_past_plain') }

  it 'captures past boards' do
    capture_past_boards('governance_board_past',
                        callouts: [{ id: 'past', selector: '#board-past', title: 'Past boards',
                                     bullets: ['Who sat on the board after each annual meeting.'] }],
                        narrative: {
                          title: 'Board tab, past boards',
                          audience: %w[community_member developer],
                          journey_step: 'As a visitor, I look up the board of an earlier year.',
                          callouts: [{ id: 'past', title: 'Past boards', description: 'Listed holders only.' }],
                          accessibility_notes: 'Each year is a disclosure with a labelled table.'
                        })
  end
end
