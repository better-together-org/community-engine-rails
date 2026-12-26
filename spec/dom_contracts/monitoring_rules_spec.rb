# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the monitoring watch list.
RSpec.describe 'Monitoring rules DOM contract', :skip_host_setup, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:locale) { I18n.default_locale }
  let!(:platform) { configure_host_platform }
  let(:user) { find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager) }
  let!(:rule) { create(:better_together_monitoring_rule, platform:) }

  before { login(user.email, 'SecureTest123!@#') }

  def page_html
    Nokogiri::HTML(response.body)
  end

  it 'exposes the list, its rows, the form and the link from the case queue', :aggregate_failures do
    get better_together.safety_monitoring_rules_path(locale:)
    expect(page_html.at_css("#monitoring-rules-table ##{ActionView::RecordIdentifier.dom_id(rule)}")).to be_present
    expect(page_html.at_css('#monitoring-rule-form #save-monitoring-rule')).to be_present

    get better_together.safety_cases_path(locale:)
    expect(page_html.at_css('#monitoring-rules-link')).to be_present
  end

  it 'exposes the provider choice when the operator defined a self-hosted one', :aggregate_failures do
    BetterTogether::ContentMonitoring.register_provider(
      BetterTogether::ContentMonitoring::WebhookProvider.new(name: 'stub', endpoint: 'https://scanner.example.test',
                                                             secret: 's' * 32, hosting: :self_hosted)
    )

    get better_together.safety_monitoring_rules_path(locale:)

    expect(page_html.at_css('#monitoring-provider-form #monitoring-provider-select')).to be_present
    expect(page_html.at_css('#save-monitoring-provider')).to be_present
  ensure
    BetterTogether.clear_adapters!(:content_monitoring)
  end

  it 'exposes the flagged text card, the reveal page and the held notice', :aggregate_failures do
    rule.update!(severity: 'high')
    held = create(:better_together_post, :published, platform:, title: rule.value)
    own = create(:better_together_post, :published, platform:, creator: user.person, title: rule.value)
    safety_case = BetterTogether::Report.holding.find_by!(reportable: held).safety_case

    get better_together.safety_case_path(safety_case, locale:)
    expect(page_html.at_css('#safety-case-flagged-content #reveal-flagged-content')).to be_present

    post better_together.reveal_safety_case_flagged_content_path(safety_case, locale:)
    %w[#flagged-content-text #flagged-content-state #release-flagged-content #uphold-flagged-content
       #back-to-case].each { |selector| expect(page_html.at_css(selector)).to be_present }

    # Only the writer is shown a held record, with the notice.
    get better_together.post_path(own, locale:)
    expect(page_html.at_css('.held-notice')).to be_present
  end
end
