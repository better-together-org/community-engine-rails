# frozen_string_literal: true

# Capture command (run from repo root):
#   RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec \
#     spec/docs_screenshots/better_together/forum_topics_spec.rb

require 'rails_helper'

RSpec.describe 'Documentation screenshots for the topics view',
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) do
    configure_host_platform.tap do |host|
      host.update!(privacy: 'public', requires_invitation: false, feature_gate_rollouts: { 'forum_views' => 'stable' })
    end
  end
  let(:community) { create(:better_together_community, platform:, privacy: 'public', name: 'Harbour') }
  let(:member) { create(:better_together_user, :confirmed, password: 'SecureTest123!@#') }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = platform
    create(:better_together_person_community_membership, joinable: community, member: member.person, status: 'active')
    grant_content_publishing_agreement(member.person)
    topics
  end

  after { Current.platform = nil }

  def topics
    pinned_topic
    topic('Who has a tile cutter?', repairs, 1.day.ago)
    reply(topic('Rain barrels for shared beds', gardens, 2.days.ago), 2.hours.ago)
  end

  def pinned_topic
    reply(topic('Spring seed swap', gardens, 3.days.ago, pinned_at: Time.current), 1.day.ago)
  end

  def gardens
    @gardens ||= create(:category, platform:, name: 'Gardens', color: '#1f6f43')
  end

  def repairs
    create(:category, platform:, name: 'Repairs', color: '#F0E442')
  end

  def reply(post, at)
    create(:comment, commentable: post, creator: member.person, platform:, created_at: at)
  end

  def topic(title, category, published_at, **attributes)
    create(:better_together_post, title:, platform:, community:, privacy: 'public', published_at:, **attributes)
      .tap { |post| post.categories << category }
  end

  def metadata_for(flow)
    { locale: I18n.default_locale, role: 'community_member', feature_set: 'forum_topics', flow:,
      source_spec: self.class.metadata[:file_path] }
  end

  def open_index(view)
    capybara_sign_in_user(member.email, 'SecureTest123!@#')
    visit better_together.posts_path(locale: I18n.default_locale, community_id: community.slug)
    return if view == 'card'

    click_button I18n.t('better_together.view_switcher.change_view')
    click_button I18n.t('better_together.view_switcher.button_label',
                        view: I18n.t("better_together.view_switcher.types.#{view}"))
    expect_listing
  end

  def expect_listing
    expect(page).to have_css('#topics-list')
    page.execute_script("document.querySelectorAll('.alert').forEach((el) => el.remove())")
  end

  def expect_capture(name, view:, callouts: [])
    BetterTogether::CapybaraScreenshotEngine.capture(name, device: :both, metadata: metadata_for(name), callouts:) do
      open_index(view)
    end
  end

  it 'captures the topics view' do
    callouts = [{ id: 'topics', selector: '#topics-list', title: 'Topics',
                  bullets: ['Pinned topics first, then the latest reply.',
                            'Counts cover only replies this member can read.'] }]

    expect_capture('forum_topics', view: 'topics', callouts:)
    expect_capture('forum_topics_plain', view: 'topics')
  end
end
