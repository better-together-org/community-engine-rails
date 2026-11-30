# frozen_string_literal: true

require 'rails_helper'

# In a real browser, as a platform manager: the billing charts on the metrics page, and the saved reports (make one, find its
# download, delete it).
RSpec.describe 'Billing reports', :js, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper

  include_context 'with clean billing processors'
  include_context 'with builtin billing processors'
  include_context 'with billing switched on'
  include_context 'with billing report data'

  let(:reports_path) { "/#{I18n.default_locale}/host/metrics/billing_reports" }

  before do
    Current.platform = host_platform
    [[40, 10_000, 1500], [8, 4_000, 600]].each do |days, cents, tax|
      order = paid_order(paid_at: days.days.ago)
      line_for(order, cents:, taxes: [['HST', 0.15, tax]])
      pay(order, processor: 'cash')
    end
    capybara_login_as_platform_manager
  end

  after { Current.platform = nil }

  it 'draws the revenue and tax-by-rate charts and the summary (F5)', :aggregate_failures do
    visit "/#{I18n.default_locale}/host/metrics/reports"
    find('#billing-tab').click
    expect(page).to have_css('#chart-billing-revenue canvas', wait: 10)
    expect(page).to have_css('#chart-billing-tax-by-rate canvas')
    expect(page).to have_css('#billing-summary-cad-table')
    expect(JSON.parse(find('#chart-billing-revenue canvas')['data-chart-data'])).not_to be_empty
  end

  it 'makes a report, offers its download and deletes it (F4)', :aggregate_failures do
    visit reports_path
    find('#billing-report-new-link').click
    expect(page).to have_css('turbo-frame#new_billing_report #billing-report-form', wait: 10)
    fill_in 'billing-report-from', with: 2.months.ago.to_date.iso8601
    fill_in 'billing-report-to', with: Date.current.iso8601
    click_button 'billing-report-submit'
    Timeout.timeout(15) { sleep 0.2 until BetterTogether::Metrics::BillingReport.exists? }
    report = BetterTogether::Metrics::BillingReport.order(:created_at).last
    BetterTogether::Metrics::GenerateBillingReportJob.perform_now(report.id)
    visit reports_path
    expect(page).to have_css('#billing-reports-table', wait: 10)
    expect(page).to have_css("#billing_report_#{report.id}")
    expect(report.reload.report_file).to be_attached
    expect(page).to have_css("#billing_report_#{report.id} a[href*='download']")

    accept_confirm { find("#billing_report_#{report.id} button, #billing_report_#{report.id} input[type=submit]", match: :first).click }
    expect(page).to have_no_css("#billing_report_#{report.id}", wait: 10)
    expect(BetterTogether::Metrics::BillingReport.exists?(report.id)).to be(false)
  end
end
