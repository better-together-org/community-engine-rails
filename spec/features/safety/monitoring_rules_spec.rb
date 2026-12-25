# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Monitoring rules', :accessibility, :js, :no_auth, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) { configure_host_platform }
  let(:locale) { I18n.default_locale }
  let(:password) { 'SecureTest123!@#' }
  let(:manager) { find_or_create_test_user('manager@example.test', password, :platform_manager) }

  before { Current.platform = platform }
  after { Current.platform = nil }

  def expect_no_axe_violations
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  def add_rule(value)
    select I18n.t('better_together.monitoring_rules.kinds.phrase'),
           from: I18n.t('better_together.monitoring_rules.attributes.kind')
    fill_in I18n.t('better_together.monitoring_rules.attributes.value'), with: value
    click_button I18n.t('better_together.monitoring_rules.add')
  end

  it 'AC-S3 lets a reviewer manage the list, and a match reaches the case queue once', :aggregate_failures do
    capybara_sign_in_user(manager.email, password)
    visit better_together.safety_cases_path(locale:)
    click_link I18n.t('better_together.monitoring_rules.title')
    expect(page).to have_css('#monitoring-rules-empty')
    expect_no_axe_violations

    add_rule('Cheap Pills')
    expect(page).to have_css('#monitoring-rules-table th', text: 'cheap pills')
    expect_no_axe_violations

    add_rule('cheap pills')
    expect(page).to have_css('#monitoring-rule-form .alert')
    expect_no_axe_violations

    comment = create(:comment, platform:, content: 'cheap pills here')
    comment.update!(content: 'cheap pills there')
    report = BetterTogether::Report.source_monitoring.where(reportable: comment).sole

    visit better_together.safety_case_path(report.safety_case, locale:)
    expect(page).to have_css('#safety-case-reporter', text: I18n.t('better_together.safety_cases.show.automated_reporter'))
    expect(page).to have_text('cheap pills')
  end

  it 'AC-S3 lets a reviewer change and delete a rule', :aggregate_failures do
    rule = create(:better_together_monitoring_rule, platform:, value: 'lottery')
    capybara_sign_in_user(manager.email, password)
    visit better_together.safety_monitoring_rules_path(locale:)

    within("##{ActionView::RecordIdentifier.dom_id(rule)}") { click_link I18n.t('better_together.monitoring_rules.edit') }
    expect(page).to have_css('#monitoring-rule-edit')
    expect_no_axe_violations
    fill_in I18n.t('better_together.monitoring_rules.attributes.value'), with: 'raffle'
    click_button I18n.t('better_together.monitoring_rules.save')
    expect(page).to have_css("##{ActionView::RecordIdentifier.dom_id(rule)} th", text: 'raffle')

    accept_confirm do
      within("##{ActionView::RecordIdentifier.dom_id(rule)}") { find('.btn-outline-danger').click }
    end
    expect(page).to have_css('#monitoring-rules-empty')
  end

  it 'AC-S7 lets a reviewer choose a provider the operator defined, saying who runs it', :aggregate_failures do
    { 'ours' => :self_hosted, 'theirs' => :third_party }.each do |name, hosting|
      BetterTogether::ContentMonitoring.register_provider(
        BetterTogether::ContentMonitoring::WebhookProvider.new(name:, endpoint: "https://#{name}.example.test",
                                                               secret: 's' * 32, hosting:)
      )
    end
    capybara_sign_in_user(manager.email, password)
    visit better_together.safety_monitoring_rules_path(locale:)
    third = I18n.t('better_together.monitoring_rules.provider.third_party', name: 'theirs')
    expect(page).to have_css('#monitoring-provider-select option', text: third)
    expect_no_axe_violations

    select 'ours', from: I18n.t('better_together.monitoring_rules.provider.label')
    find_by_id('save-monitoring-provider').click

    expect(page).to have_text(I18n.t('better_together.monitoring_rules.provider.saved'))
    expect(platform.reload.content_monitoring_provider).to eq('ours')
    expect_no_axe_violations
  ensure
    BetterTogether.clear_adapters!(:content_monitoring)
  end

  it 'AC-X2 keeps the list from members' do
    create(:better_together_monitoring_rule, platform:, value: 'lottery')
    member = create(:better_together_user, :confirmed, password:)
    capybara_sign_in_user(member.email, password)

    visit better_together.safety_monitoring_rules_path(locale:)

    expect(page).to have_no_text('lottery')
  end
end
