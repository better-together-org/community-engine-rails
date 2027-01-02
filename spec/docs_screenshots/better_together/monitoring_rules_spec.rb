# frozen_string_literal: true

# Capture command (run from repo root):
#   RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec spec/docs_screenshots/better_together/monitoring_rules_spec.rb

require 'rails_helper'

RSpec.describe 'Documentation screenshots for monitoring rules',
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
  let(:password) { 'SecureTest123!@#' }
  let(:manager) { find_or_create_test_user('manager@example.test', password, :platform_manager) }

  let(:writer) { find_or_create_test_user('writer@example.test', password, :user) }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = platform
    create(:better_together_monitoring_rule, platform:, kind: 'phrase', value: 'cheap pills', severity: 'high')
    create(:better_together_monitoring_rule, platform:, kind: 'link_domain', value: 'bad.example')
  end

  after { Current.platform = nil }

  def metadata_for(flow)
    { locale: I18n.default_locale, role: 'platform_manager', feature_set: 'content_monitoring', flow:,
      source_spec: self.class.metadata[:file_path] }
  end

  # rubocop:disable-next Metrics/ParameterLists
  def expect_both_captures(name, path, selector:, title:, bullets:, viewer: manager)
    [[name, [{ id: name, selector:, title:, bullets: }]], ["#{name}_plain", []]].each do |file, callouts|
      BetterTogether::CapybaraScreenshotEngine.capture(file, device: :both, metadata: metadata_for(file), callouts:) do
        Capybara.reset_sessions!
        @capybara_signed_in_user_email = nil
        capybara_sign_in_user(viewer.email, password)
        visit path
        expect(page).to have_css(selector)
        page.execute_script("document.querySelectorAll('.alert:not(.held-notice)').forEach((el) => el.remove())")
        page.execute_script('document.querySelector(arguments[0]).scrollIntoView({ block: "center", behavior: "instant" })',
                            selector)
      end
    end
  end

  it 'captures the watch list' do
    expect_both_captures('monitoring_rules', better_together.safety_monitoring_rules_path(locale: I18n.default_locale),
                         selector: '#monitoring-rules-table', title: 'What this platform watches for',
                         bullets: ['Matched exactly, inside the platform', 'A match opens a safety case'])
  end

  it 'captures the provider choice' do
    BetterTogether::ContentMonitoring.register_provider(
      BetterTogether::ContentMonitoring::WebhookProvider.new(name: 'local-scanner', label: 'Scanner on our server',
                                                             endpoint: 'https://scanner.example.test',
                                                             secret: 's' * 32, hosting: :self_hosted)
    )
    expect_both_captures('monitoring_provider', better_together.safety_monitoring_rules_path(locale: I18n.default_locale),
                         selector: '#monitoring-provider', title: 'Stronger scanning, on your terms',
                         bullets: ['Only services the server operator defined', 'No names or account details are sent'])
  ensure
    BetterTogether.clear_adapters!(:content_monitoring)
  end

  it 'captures the content checks a member reads and controls' do
    choose_scanner(BetterTogether::Platform.find_by!(host: true))
    expect_both_captures('monitoring_consent', better_together.settings_path(locale: I18n.default_locale, anchor: 'preferences'),
                         selector: '#content-checks', title: 'Your words, your say',
                         bullets: ['Says what is checked and where it goes', 'Off until you agree, and you can withdraw'])
  ensure
    BetterTogether.clear_adapters!(:content_monitoring)
  end

  it 'captures an automated case' do
    comment = create(:comment, platform:, content: 'cheap pills')
    safety_case = BetterTogether::Report.source_monitoring.where(reportable: comment).sole.safety_case
    expect_both_captures('monitoring_case', better_together.safety_case_path(safety_case, locale: I18n.default_locale),
                         selector: 'dl:has(> #safety-case-reporter)', title: 'Raised automatically',
                         bullets: ['No person is named as reporter', 'The reason names the rule, not the words'])
  end

  it 'captures the reveal of held content and what its writer sees' do
    held = create(:better_together_post, :published, :public, platform:, creator: writer.person,
                                                              author: writer.person, title: 'Get cheap pills')
    safety_case = BetterTogether::Report.holding.find_by!(reportable: held).safety_case
    case_path = better_together.safety_case_path(safety_case, locale: I18n.default_locale)
    expect_both_captures('monitoring_flagged', case_path,
                         selector: '#safety-case-flagged-content', title: 'Read only when asked',
                         bullets: ['The flagged text is not on the page', 'Each reading is noted on the case'])

    [['monitoring_reveal', [{ id: 'reveal', selector: '#flagged-content-text', title: 'The flagged text alone',
                              bullets: ['Nothing around it is shown'] },
                            { id: 'decide', selector: '#flagged-content-actions', title: 'Decide',
                              bullets: ['Release it or uphold the flag'] }]],
     ['monitoring_reveal_plain', []]].each do |file, callouts|
      BetterTogether::CapybaraScreenshotEngine.capture(file, device: :both, metadata: metadata_for(file), callouts:) do
        capybara_sign_in_user(manager.email, password)
        visit case_path
        click_button I18n.t('better_together.monitoring_rules.review.reveal')
        expect(page).to have_css('#flagged-content-text', text: 'Get cheap pills')
        expect(page).to have_button(I18n.t('better_together.monitoring_rules.review.release'))
        expect(page).to have_button(I18n.t('better_together.monitoring_rules.review.uphold'))
      end
    end

    expect_both_captures('monitoring_held', better_together.post_path(held, locale: I18n.default_locale),
                         selector: '.held-notice', title: 'What the writer sees',
                         bullets: ['Only the writer can see it until a decision'], viewer: writer)
  end
end
