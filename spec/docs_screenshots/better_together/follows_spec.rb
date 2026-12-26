# frozen_string_literal: true

# Capture command (run from repo root):
#   RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec \
#     spec/docs_screenshots/better_together/follows_spec.rb

require 'rails_helper'

RSpec.describe 'Documentation screenshots for following',
               :docs_screenshot, :js, :no_auth, :notices, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) { configure_host_platform }
  let(:locale) { I18n.default_locale }
  let(:community) { create(:better_together_community, platform:, privacy: 'public', name: 'Harbour Neighbours') }
  let(:category) { create(:category, platform:, name: 'Announcements') }
  let(:member) { notice_member(platform, email: 'follow-docs@example.test') }
  let!(:topic) do
    create(:better_together_post, platform:, community:, privacy: 'community', title: 'Garden plans',
                                  categories: [category], published_at: 1.day.ago)
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = platform
    notice_community_member(community, member)
  end

  after { Current.platform = nil }

  def expect_capture(slug, selector, title, bullets)
    { slug => [{ id: 'main', selector:, title:, bullets: }], "#{slug}_plain" => [] }.each do |name, callouts|
      result = BetterTogether::CapybaraScreenshotEngine.capture(
        name, device: :both, callouts:, narrative: narrative_for(title, bullets), metadata: metadata_for(slug)
      ) do
        yield
        expect(page).to have_css(selector)
        page.execute_script("document.querySelector('#{selector}').scrollIntoView({block: 'center', behavior: 'instant'})")
      end
      expect(result[:desktop]).to end_with("#{name}.png")
    end
  end

  def metadata_for(flow)
    { locale:, role: 'community_member', feature_set: 'notices', flow:, source_spec: self.class.metadata[:file_path] }
  end

  def narrative_for(title, bullets)
    { title:, audience: %w[end_user community_organizer], journey_step: title,
      callouts: [{ id: 'main', title:, description: bullets.join(' ') }],
      accessibility_notes: 'Controls are labelled buttons, reachable by keyboard.' }
  end

  def open_page(path)
    capybara_sign_in_user(member.email, 'SecureTest123!@#')
    visit path
  end

  it 'captures the watch button on a post' do
    expect_capture('follow_post', '.post-follow', 'Watch a discussion',
                   ['Get told about new replies. Replying starts watching too.']) do
      open_page(better_together.post_path(topic, locale:))
    end
  end

  it 'captures the community follow panel' do
    expect_capture('follow_community', '#community-follows', 'Follow categories and mute announcements',
                   ['Announcements arrive unless muted. Categories are quiet until followed.']) do
      open_page(better_together.community_path(community, locale:))
    end
  end
end
