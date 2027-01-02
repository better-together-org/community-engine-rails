# frozen_string_literal: true

# Capture command (run from repo root):
#   RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec \
#     spec/docs_screenshots/better_together/rich_replies_spec.rb

require 'rails_helper'

RSpec.describe 'Documentation screenshots for rich replies',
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
  let(:topic) do
    create(:better_together_post, title: 'Spring seed swap', platform:, community:, privacy: 'public',
                                  published_at: 1.day.ago)
  end
  let(:author) { create(:better_together_person, name: 'Sam Rivera') }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = platform
    switch_rich_replies('stable')
  end

  after do
    switch_rich_replies('off') if ENV['RUN_DOCS_SCREENSHOTS'] == '1'
    Current.platform = nil
  end

  def switch_rich_replies(rollout)
    platform.update!(feature_gate_rollouts: platform.feature_gate_rollouts.to_h.merge('rich_replies' => rollout))
  end

  def thread
    @thread ||= begin
      first = say(2.hours.ago, content: nil,
                               rich_content: '<div>I can bring <strong>tomato</strong> seedlings.</div>')
      second = say(1.hour.ago, content: 'Saturday works for me.', reply_to: first)
      say(50.minutes.ago, content: 'Morning or afternoon?', reply_to: second)
      say(40.minutes.ago, content: 'Separately: who has spare pots?')
      first
    end
  end

  def say(at, **words)
    create(:comment, commentable: topic, creator: author, platform:, created_at: at, **words)
  end

  def metadata_for(flow)
    { locale: I18n.default_locale, role: 'platform_manager', feature_set: 'rich_replies', flow:,
      source_spec: self.class.metadata[:file_path] }
  end

  def open_page(path, selector)
    capybara_sign_in_user(manager.email, password)
    visit path
    expect(page).to have_css(selector)
    page.execute_script("document.querySelectorAll('.alert').forEach((el) => el.remove())")
    wait_for_layout
    # Instant, so nothing is still moving when the page is measured. Plain captures need it too.
    page.execute_script('document.querySelector(".comments-section").scrollIntoView({ behavior: "instant" })')
  end

  # The banner and the editor change the layout when they arrive; callouts are placed after that.
  def wait_for_layout
    expect(page).to have_css('#new_comment trix-editor')
    page.document.synchronize(Capybara.default_max_wait_time, errors: [Capybara::ExpectationNotMet]) do
      loaded = page.evaluate_script('Array.from(document.images).every((img) => img.complete)')
      raise Capybara::ExpectationNotMet, 'images still loading' unless loaded
    end
  end

  def expect_capture(name, path:, selector:, callouts: [])
    BetterTogether::CapybaraScreenshotEngine.capture(name, device: :both, metadata: metadata_for(name), callouts:) do
      open_page(path, selector)
      expect(page).to have_css(selector)
    end
  end

  def expect_both_captures(name, path:, selector:, title:, bullets:)
    expect_capture(name, path:, selector:, callouts: [{ id: name, selector:, title:, bullets: }])
    expect_capture("#{name}_plain", path:, selector:)
  end

  it 'captures a thread with a formatted reply and an answer' do
    thread
    expect_both_captures('rich_replies_thread', path: better_together.post_path(topic, locale: I18n.default_locale),
                                                selector: '.comment-thread:has(.comment-in-reply-to)', title: 'Replying in context',
                                                bullets: ['Answers sit under what they answer, joined by a line',
                                                          'Each thread can be hidden and shown',
                                                          'Replies can hold formatting'])
  end

  it 'captures the reply form while answering someone' do
    path = better_together.post_path(topic, locale: I18n.default_locale, reply_to: thread.id)
    expect_both_captures('rich_replies_form', path:, selector: '#new_comment', title: 'Answering a reply',
                                              bullets: ['The form says who is being answered',
                                                        'Formatting tools wrap on narrow screens'])
  end
end
