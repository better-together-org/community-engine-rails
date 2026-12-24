# frozen_string_literal: true

# Capture command (run from repo root):
#   RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec spec/docs_screenshots/better_together/unread_spec.rb

require 'rails_helper'

RSpec.describe 'Documentation screenshots for new and unread discussions',
               :docs_screenshot,
               :js,
               :no_auth,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) do
    configure_host_platform.tap { |host| host.update!(privacy: 'public', requires_invitation: false) }
  end
  let(:community) { create(:better_together_community, platform:, privacy: 'public', name: 'Harbour') }
  let(:password) { 'SecureTest123!@#' }
  let(:manager) { find_or_create_test_user('manager@example.test', password, :platform_manager) }
  let(:author) { create(:better_together_person, name: 'Sam Rivera') }
  let(:topic) { discussion('Spring seed swap') }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = platform
    switch_forum_views('stable')
  end

  after do
    switch_forum_views('off') if ENV['RUN_DOCS_SCREENSHOTS'] == '1'
    Current.platform = nil
  end

  def switch_forum_views(rollout)
    platform.update!(feature_gate_rollouts: platform.feature_gate_rollouts.to_h.merge('forum_views' => rollout))
  end

  def discussion(title)
    create(:better_together_post, title:, platform:, community:, privacy: 'public', published_at: 1.day.ago)
  end

  def reply(content, at)
    create(:comment, commentable: topic, creator: author, platform:, content:, created_at: at)
  end

  def arrange
    reply('I have tomato seedlings.', 3.hours.ago)
    BetterTogether::PostReadState.create!(person: manager.person, post: topic, platform:, last_read_at: 2.hours.ago)
    reply('Count me in.', 1.hour.ago)
    reply('Saturday morning?', 30.minutes.ago)
    discussion('Tool library hours')
  end

  def metadata_for(flow)
    { locale: I18n.default_locale, role: 'platform_manager', feature_set: 'forum_unread', flow:,
      source_spec: self.class.metadata[:file_path] }
  end

  def expect_both_captures(name, selector:, title:, bullets:, &open_page)
    [[name, [{ id: name, selector:, title:, bullets: }]], ["#{name}_plain", []]].each do |file, callouts|
      BetterTogether::CapybaraScreenshotEngine.capture(file, device: :both, metadata: metadata_for(file), callouts:) do
        open_page.call
        expect(page).to have_css(selector)
        page.execute_script("document.querySelectorAll('.alert').forEach((el) => el.remove())")
        page.execute_script('document.querySelector(arguments[0]).scrollIntoView({ block: "center", behavior: "instant" })',
                            selector)
      end
    end
  end

  def topics_view
    capybara_sign_in_user(manager.email, password)
    visit better_together.posts_path(locale: I18n.default_locale)
    return if page.has_css?('#topics-list', wait: 1)

    click_button I18n.t('better_together.view_switcher.change_view')
    click_button I18n.t('better_together.view_switcher.button_label',
                        view: I18n.t('better_together.view_switcher.types.topics'))
  end

  it 'captures the topics view with new and unread marks' do
    arrange
    expect_both_captures('unread_topics', selector: '.topic-unread', title: 'What changed',
                                          bullets: ['Unread replies are counted and linked',
                                                    'A topic never opened is marked new']) { topics_view }
  end

  it 'captures a discussion with unread replies marked' do
    arrange
    path = better_together.post_path(topic, locale: I18n.default_locale)
    expect_both_captures('unread_replies', selector: '#first-unread-link', title: 'Picking up where you left off',
                                           bullets: ['A link jumps to the first unread reply',
                                                     'Replies since your last visit are marked']) do
      # Opening the page marks it read, so each capture starts from the earlier visit again.
      BetterTogether::PostReadState.where(person: manager.person, post: topic).update_all(last_read_at: 2.hours.ago)
      capybara_sign_in_user(manager.email, password)
      visit path
    end
  end
end
