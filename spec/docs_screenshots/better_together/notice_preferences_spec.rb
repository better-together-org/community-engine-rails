# frozen_string_literal: true

# Capture command (run from repo root):
#   RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec \
#     spec/docs_screenshots/better_together/notice_preferences_spec.rb

require 'rails_helper'

RSpec.describe 'Documentation screenshots for switchable notices',
               :docs_screenshot, :js, :no_auth, :notices, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) { configure_host_platform }
  let(:user) { notice_member(platform, email: 'notices-docs@example.test') }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = platform
    add_notice_mailing_address(platform.primary_community)
    ActionMailer::Base.deliveries.clear
  end

  after { Current.platform = nil }

  def expect_capture(slug, selector, title, bullets, &)
    result = BetterTogether::CapybaraScreenshotEngine.capture(
      slug, device: :both, metadata: metadata_for(slug), narrative: narrative_for(title, bullets),
            callouts: [{ id: 'main', selector:, title:, bullets: }]
    ) do
      yield
      expect(page).to have_css(selector)
      page.execute_script("document.querySelector('#{selector}').scrollIntoView({block: 'start'})")
    end
    expect(result[:desktop]).to end_with("#{slug}.png")
  end

  def metadata_for(slug)
    { locale: I18n.default_locale, role: 'member', feature_set: 'notices', flow: slug,
      source_spec: self.class.metadata[:file_path] }
  end

  def narrative_for(title, bullets)
    { title:, audience: %w[end_user], journey_step: title,
      callouts: [{ id: 'main', title:, description: bullets.join(' ') }],
      accessibility_notes: 'Controls are labelled and reachable by keyboard.' }
  end

  def token(kind = 'outage')
    BetterTogether::NoticeUnsubscribeToken.generate(person: user.person, kind:, platform:)
  end

  it 'captures the notice switches in settings' do
    expect_capture('notice_preferences_settings', '#notice-preferences', 'Choose your notices',
                   ['One switch for each kind of notice.', 'Off stops it in the app and by email.']) do
      capybara_sign_in_user(user.email, 'SecureTest123!@#')
      visit better_together.settings_path(locale: I18n.default_locale)
      find('#preferences-tab').click
      # The tab fades in; capture only once it is fully opaque.
      expect(page).to have_css('.tab-pane.show.active #notice-preferences')
      page.document.synchronize(Capybara.default_max_wait_time, errors: [Capybara::ExpectationNotMet]) do
        opacity = page.evaluate_script("getComputedStyle(document.querySelector('.tab-pane.active')).opacity")
        raise Capybara::ExpectationNotMet, 'tab still fading' unless opacity == '1'
      end
    end
  end

  it 'captures a notice in the notifications list' do
    deliver_notice(platform, [user.person])
    expect_capture('notice_in_app', '#notifications', 'A notice in the app', ['Notices appear with other notifications.']) do
      capybara_sign_in_user(user.email, 'SecureTest123!@#')
      visit better_together.notifications_path(locale: I18n.default_locale)
    end
  end

  it 'captures the notice email' do
    deliver_notice(platform, [user.person])
    html = notice_mail_to(user.email).html_part.decoded
    expect_capture('notice_email', '#notice-footer', 'The notice email',
                   ['Sender, mailing address and unsubscribe link close every notice.']) do
      visit better_together.notice_unsubscribe_path(token: token, locale: I18n.default_locale)
      page.execute_script('document.open(); document.write(arguments[0]); document.close();', html)
    end
  end

  it 'captures the unsubscribe confirmation, result and refused link', :aggregate_failures do
    expect_capture('notice_unsubscribe_confirm', '#notice-unsubscribe', 'Confirm before unsubscribing',
                   ['Opening the link changes nothing.']) do
      visit better_together.notice_unsubscribe_path(token: token, locale: I18n.default_locale)
    end
    expect_capture('notice_unsubscribe_done', '#notice-unsubscribed', 'Unsubscribed',
                   ['Only that kind of notice is switched off.']) do
      visit better_together.notice_unsubscribe_path(token: token, locale: I18n.default_locale)
      click_button 'Unsubscribe'
    end
    expect_capture('notice_unsubscribe_invalid', '#notice-unsubscribe-invalid', 'A link that no longer works',
                   ['Altered or expired links are refused.']) do
      visit better_together.notice_unsubscribe_path(token: 'not-a-token', locale: I18n.default_locale)
    end
  end
end
