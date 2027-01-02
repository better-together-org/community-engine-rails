# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Documentation screenshots for support staff views',
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:manager) { find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager) }
  let(:host_platform) { configure_host_platform }
  let(:member_person) { create(:better_together_person, name: 'Riley (member)') }
  let(:support_request) do
    create(:better_together_support_request, platform: host_platform, requester: member_person,
                                             subject: 'I cannot add photos to my post', category: 'technical',
                                             status: 'in_progress').tap do |request|
      create(:better_together_support_message, support_request: request, author: member_person,
                                               body: 'The upload button does nothing when I choose a photo.')
      create(:better_together_support_message, support_request: request, author: manager.person, kind: 'internal_note',
                                               body: 'Looks like the same upload fault as last week.')
    end
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    manager
    support_request
  end

  after { Current.platform = nil }

  def locale = I18n.default_locale

  {
    'support_queue' => [-> { better_together.support_queue_path(locale:) }, '#support-queue-list',
                        'Requests waiting', 'Each row shows who asked, the category, the status and who has it.',
                        'Unassigned'],
    'support_queue_empty' => [-> { better_together.support_queue_path(locale:, status: 'closed') }, '#support-queue-empty',
                              'No matching requests', 'Shown when the chosen filters match no request.',
                              'Nothing waiting.'],
    'support_queue_request' => [-> { better_together.support_queue_item_path(support_request, locale:) }, '#support-thread',
                                'Replies and internal notes', 'The person who asked never sees an internal note.',
                                'Internal note'],
    'support_queue_manage' => [-> { better_together.support_queue_item_path(support_request, locale:) },
                               '#support-request-staff-actions', 'Manage the request',
                               'Take it, change its status or assign it.', 'Assigned to']
  }.each do |name, (path, selector, title, note, state)|
    it "captures #{name}" do
      ['', '_plain'].each do |suffix|
        callouts = suffix.empty? ? [{ selector:, title:, bullets: [note] }] : []
        result = BetterTogether::CapybaraScreenshotEngine.capture(
          "#{name}#{suffix}", device: :both, callouts:, metadata: { flow: name, role: 'steward', feature: 'support' }
        ) do
          capybara_login_as_platform_manager
          visit instance_exec(&path)
          expect(page).to have_css(selector)
          expect(page).to have_text(state)
          page.execute_script("document.querySelector('#{selector}').scrollIntoView({block: 'center', behavior: 'instant'})")
        end

        expect(result[:desktop]).to end_with("#{name}#{suffix}.png")
      end
    end
  end
end
