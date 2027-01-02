# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Documentation screenshots for member support views',
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:user) { find_or_create_test_user('user@example.test', 'SecureTest123!@#', :user) }
  let(:host_platform) { configure_host_platform }
  let(:support_request) do
    create(:better_together_support_request, platform: host_platform, requester: user.person,
                                             subject: 'I cannot add photos to my post', category: 'technical',
                                             status: 'waiting_on_requester').tap do |request|
      create(:better_together_support_message, support_request: request, author: user.person,
                                               body: 'The upload button does nothing when I choose a photo.')
      create(:better_together_support_message, support_request: request,
                                               author: create(:better_together_person, name: 'Sam (support)'),
                                               body: 'Thanks for telling us. Which browser are you using?')
    end
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    support_request
  end

  after { Current.platform = nil }

  def locale = I18n.default_locale

  {
    'support_help_page' => [-> { better_together.support_path(locale:) }, '#support-hub-actions',
                            'Ask for help', 'Start a request or follow the ones you already sent.', 'My requests (1 open)'],
    'support_new_request' => [-> { better_together.new_support_request_path(locale:) }, '#support-request-form',
                              'Describe the problem', 'Pick a category and say what you need. Files are optional.',
                              'What do you need help with?'],
    'support_my_requests' => [-> { better_together.support_requests_path(locale:) }, '#support-requests-list',
                              'Your requests', 'Each request shows its status and when it last changed.',
                              'Waiting for your reply'],
    'support_request_thread' => [-> { better_together.support_request_path(support_request, locale:) }, '#support-thread',
                                 'Conversation with support', 'Your message and the replies from the support team.',
                                 'Which browser are you using?']
  }.each do |name, (path, selector, title, note, state)|
    it "captures #{name}" do
      ['', '_plain'].each do |suffix|
        callouts = if suffix.empty?
                     [{ selector:, title:, bullets: [note] }]
                   else
                     []
                   end
        result = BetterTogether::CapybaraScreenshotEngine.capture(
          "#{name}#{suffix}", device: :both, callouts:, metadata: screenshot_metadata(flow: name, role: 'member')
        ) do
          capybara_login_as_user
          visit instance_exec(&path)
          expect(page).to have_css(selector)
          expect(page).to have_text(state)
          page.execute_script("document.querySelector('#{selector}').scrollIntoView({block: 'center', behavior: 'instant'})")
        end

        expect(result[:desktop]).to end_with("#{name}#{suffix}.png")
      end
    end
  end

  def screenshot_metadata(flow:, role:)
    { flow:, role:, feature: 'support' }
  end
end
