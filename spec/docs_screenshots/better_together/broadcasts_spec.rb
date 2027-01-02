# frozen_string_literal: true

# Capture command (run from repo root):
#   RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec \
#     spec/docs_screenshots/better_together/broadcasts_spec.rb

require 'rails_helper'

RSpec.describe 'Documentation screenshots for broadcasts',
               :docs_screenshot, :js, :no_auth, :notices, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers
  include HostJobsSnapshotHelper

  let(:platform) { configure_host_platform }
  let(:locale) { I18n.default_locale }
  let(:community) do
    create(:better_together_community, platform:, privacy: 'public', name: 'Harbour Neighbours')
  end
  let(:member) { notice_member(platform, email: 'broadcast-docs@example.test') }
  let(:organizer) { notice_organizer(community, notice_member(platform, email: 'organizer-docs@example.test')) }
  let(:draft) do
    create(:better_together_broadcast, platform:, community:, sender: organizer.person,
                                       subject: 'Spring clean-up on Saturday',
                                       body: 'Meet at the wharf at ten. Bring gloves.')
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = platform
    add_notice_mailing_address(community)
    add_notice_mailing_address(platform.primary_community)
    notice_community_member(community, member)
  end

  after { Current.platform = nil }

  # rubocop:disable-next Metrics/ParameterLists
  def expect_capture(slug, selector, title, bullets, role: 'community_organizer', extra: [])
    { slug => [{ id: 'main', selector:, title:, bullets: }, *extra], "#{slug}_plain" => [] }.each do |name, callouts|
      result = BetterTogether::CapybaraScreenshotEngine.capture(
        name, device: :both, callouts:, narrative: narrative_for(title, bullets), metadata: metadata_for(slug, role)
      ) do
        yield
        expect(page).to have_css(selector)
        page.execute_script("document.querySelector('#{selector}').scrollIntoView({block: 'center', behavior: 'instant'})")
      end
      expect(result[:desktop]).to end_with("#{name}.png")
    end
  end

  def metadata_for(flow, role)
    { locale:, role:, feature_set: 'notices', flow:, source_spec: self.class.metadata[:file_path] }
  end

  def narrative_for(title, bullets)
    { title:, audience: %w[community_organizer platform_organizer end_user], journey_step: title,
      callouts: [{ id: 'main', title:, description: bullets.join(' ') }],
      accessibility_notes: 'Controls are labelled and reachable by keyboard.' }
  end

  def sign_in(user)
    capybara_sign_in_user(user.email, 'SecureTest123!@#')
  end

  it 'captures the community announce button' do
    expect_capture('broadcast_community_announce', '#community-announce-link', 'Start an announcement',
                   ['Shown only to people who may announce to this community.']) do
      sign_in(organizer)
      visit better_together.community_path(community, locale:)
    end
  end

  it 'captures the host dashboard link' do
    manager = create(:better_together_user, :confirmed, :platform_manager, password: 'SecureTest123!@#')
    stub_host_jobs_summary
    expect_capture('broadcast_host_link', '#host-broadcasts-link', 'Broadcasts',
                   ['Opens the list of platform broadcasts.'], role: 'platform_manager') do
      sign_in(manager)
      visit better_together.host_dashboard_path(locale:)
      expect(page).to have_css('#host-jobs-summary-stats', wait: 10)
    end
  end

  it 'captures the compose form' do
    expect_capture('broadcast_compose', '#broadcast-form', 'Compose',
                   ['Write in one or more languages.', 'Leave the lists empty to reach every member.']) do
      sign_in(organizer)
      visit better_together.new_broadcast_path(community_id: community.id, locale:)
    end
  end

  it 'captures the preview and send controls', :aggregate_failures do
    draft
    expect_capture('broadcast_preview', '#broadcast-summary', 'Check before sending',
                   ['Status and number of recipients, then a preview for each language.']) do
      sign_in(organizer)
      visit better_together.broadcast_path(draft, locale:)
    end
    expect_capture('broadcast_send', '#broadcast-send-form', 'Send now',
                   ['Nothing is sent until the box is ticked.'],
                   extra: [{ id: 'later', selector: '#broadcast-schedule-form', title: 'Or send later',
                             bullets: ['Choose a date and time, then tick the box.'] }]) do
      sign_in(organizer)
      visit better_together.broadcast_path(draft, locale:)
    end
  end

  it 'captures the list' do
    draft
    expect_capture('broadcast_index', '#broadcasts-list', 'Your broadcasts', ['Drafts, scheduled and sent messages.']) do
      sign_in(organizer)
      visit better_together.broadcasts_path(locale:)
    end
  end

  it 'captures what a recipient reads' do
    perform_enqueued_jobs { draft.notifier.deliver([member.person]) }
    Current.platform = platform
    draft.update!(status: 'sent', sent_at: Time.current)
    report = { id: 'report', selector: '#broadcast-show .bt-content-actions__trigger', title: 'Report it',
               bullets: ['The actions menu has the report option.'] }
    expect_capture('broadcast_recipient', '#broadcast-body', 'Read an announcement',
                   ['Recipients see the message in full.'], role: 'member', extra: [report]) do
      sign_in(member)
      visit better_together.broadcast_path(draft, locale:)
      expect(page).to have_css('#broadcast-show .bt-content-actions [role="menuitem"]', visible: :all, text: /report/i)
    end
  end
end
