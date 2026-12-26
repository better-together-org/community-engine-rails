# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Documentation screenshots for public support views',
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:host_platform) { configure_host_platform }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after { Current.platform = nil }

  def locale = I18n.default_locale

  def guest_link(status)
    request = create(:better_together_support_request, platform: host_platform, requester: nil, source: 'public',
                                                       status:, guest_name: 'Pat', guest_email: 'pat@example.test',
                                                       subject: 'I cannot sign in', category: 'sign_in_account')
    create(:better_together_support_message, support_request: request, author: nil,
                                             body: 'My password reset email never arrives.')
    better_together.support_guest_request_path(token: request.generate_token_for(:guest_access), locale:)
  end

  {
    'support_public_form' => [-> { better_together.new_support_contact_path(locale:) }, '#public-support-form'],
    'support_public_sent' => [-> { better_together.support_contact_sent_path(locale:) }, '#support-contact-sent'],
    'support_guest_confirm' => [-> { guest_link('unconfirmed') }, '#confirm-support-request-btn'],
    'support_guest_thread' => [-> { guest_link('waiting_on_requester') }, '#support-thread'],
    'support_guest_expired' => [-> { better_together.support_guest_request_path(token: 'x', locale:) },
                                '#support-link-expired'],
    'support_sign_in_help' => [-> { better_together.new_user_session_path(locale:) }, '#trouble-signing-in-link']
  }.each do |name, (path, selector)|
    it "captures #{name}" do
      ['', '_plain'].each do |suffix|
        url = instance_exec(&path)
        callouts = suffix.empty? ? [{ selector:, title: name.tr('_', ' ').capitalize, bullets: ['Signed out'] }] : []
        result = BetterTogether::CapybaraScreenshotEngine.capture(
          "#{name}#{suffix}", device: :both, callouts:, metadata: { flow: name, role: 'public', feature: 'support' }
        ) do
          visit url
          expect(page).to have_css(selector)
          page.execute_script("document.querySelector('#{selector}').scrollIntoView({block: 'center'})")
        end

        expect(result[:desktop]).to end_with("#{name}#{suffix}.png")
      end
    end
  end
end
