# frozen_string_literal: true

# Capture command (run from repo root):
#   RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec \
#     spec/docs_screenshots/better_together/forum_moderation_spec.rb

require 'rails_helper'

RSpec.describe 'Documentation screenshots for reply and topic moderation',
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
  end

  after { Current.platform = nil }

  def reply(content, at)
    create(:comment, commentable: topic, creator: author, platform:, content:, created_at: at)
  end

  def thread
    @thread ||= {
      edited: reply('I have tomato seedlings to share.', 3.hours.ago),
      hidden: reply('Buy followers at my site.', 2.hours.ago),
      removed: reply('Posted in the wrong place.', 1.hour.ago)
    }
  end

  def moderate_thread
    topic.update!(pinned_at: Time.current, locked_at: Time.current)
    thread[:edited].update!(content: 'I have tomato and bean seedlings to share.')
    thread[:hidden].hide!(manager.person)
    thread[:removed].remove!
  end

  def metadata_for(flow)
    { locale: I18n.default_locale, role: 'platform_manager', feature_set: 'forum_moderation', flow:,
      source_spec: self.class.metadata[:file_path] }
  end

  def open_page(path, selector)
    capybara_sign_in_user(manager.email, password)
    visit path
    expect(page).to have_css(selector)
    wait_for_images
    page.execute_script("document.querySelectorAll('.alert').forEach((el) => el.remove())")
    page.execute_script('document.querySelector(arguments[0]).scrollIntoView({ block: "center", behavior: "instant" })', selector)
  end

  # The banner changes the layout when it arrives; callouts are placed after that.
  def wait_for_images
    page.document.synchronize(Capybara.default_max_wait_time, errors: [Capybara::ExpectationNotMet]) do
      loaded = page.evaluate_script('Array.from(document.images).every((img) => img.complete)')
      raise Capybara::ExpectationNotMet, 'images still loading' unless loaded
    end
  end

  def expect_capture(name, path:, selector:, callouts: [])
    BetterTogether::CapybaraScreenshotEngine.capture(name, device: :both, metadata: metadata_for(name), callouts:) do
      open_page(path, selector)
      expect(page).to have_css(selector)
      yield if block_given?
    end
  end

  def both_captures(name, path:, selector:, title:, bullets:, &)
    expect_capture(name, path:, selector:, callouts: [{ id: name, selector:, title:, bullets: }], &)
    expect_capture("#{name}_plain", path:, selector:, &)
  end

  it 'captures a moderated thread' do # rubocop:disable RSpec/NoExpectationExample
    moderate_thread

    both_captures('forum_moderation', path: better_together.post_path(topic, locale: I18n.default_locale),
                                      selector: "##{thread[:hidden].anchor_id}", title: 'Hidden reply',
                                      bullets: ['Its author and moderators still see the words.',
                                                'Others see nothing of it.']) do
      within("##{thread[:hidden].anchor_id}") do
        expect(page).to have_css('.comment-hidden')
        expect(page).to have_css('.comment-body', text: 'Buy followers')
      end
    end
  end

  it 'captures the evidence on a safety case' do # rubocop:disable RSpec/NoExpectationExample
    report = create(:report, reportable: thread[:hidden], reporter: create(:better_together_person), platform:,
                             category: 'harassment', harm_level: 'low', requested_outcome: 'content_review',
                             reason: 'Advertising')
    thread[:hidden].update!(content: 'Nothing to see here.')

    both_captures('forum_safety_evidence',
                  path: better_together.safety_case_path(report.safety_case, locale: I18n.default_locale),
                  selector: '#safety-case-evidence', title: 'Earlier versions',
                  bullets: ['The words as reported are kept after an edit.'])
  end
end
