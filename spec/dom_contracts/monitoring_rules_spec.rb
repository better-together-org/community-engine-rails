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
end
