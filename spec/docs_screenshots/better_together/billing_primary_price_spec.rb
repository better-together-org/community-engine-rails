# frozen_string_literal: true

require 'rails_helper'

# Not run in normal CI (needs RUN_DOCS_SCREENSHOTS=1 and a browser):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/billing_primary_price_spec.rb'
# The identifiers it targets are locked by spec/dom_contracts/billing_primary_price_spec.rb.
RSpec.describe 'Documentation screenshots for the primary price', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :no_auth,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  include_context 'with orders fixtures'
  include_context 'with builtin billing processors'
  include_context 'with billing switched on'

  let!(:plan) do
    create(:better_together_billing_plan, :unlinked, processor: nil, accepted_payment_methods: %w[cash], billing_interval: 'month',
                                                     name: 'Supporter', currency: 'USD', amount_cents: 1000, listed: true)
  end
  let!(:monthly) { plan.current_price }
  let!(:yearly) do
    create(:better_together_billing_price, product: plan, platform: plan.platform, kind: 'recurring', interval: 'year',
                                           amount_cents: 10_000, currency: 'USD')
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after { Current.platform = nil }

  def dom_id(*) = ActionView::RecordIdentifier.dom_id(*)

  def screenshot_metadata(flow:)
    { locale: I18n.default_locale, role: 'platform_manager', feature_set: 'billing_primary_price', flow:,
      source_spec: self.class.metadata[:file_path] }
  end

  it 'captures a plan with prices and no primary price yet' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'billing_primary_price_none',
      device: :both,
      metadata: screenshot_metadata(flow: 'billing_primary_price_none'),
      callouts: [{ id: 'choose', selector: "##{dom_id(yearly, :make_primary_btn)}", title: 'Make primary',
                   avoid_container_selector: 'main',
                   bullets: ['Chooses the price a buyer is offered first.'] }]
    ) do
      capybara_login_as_platform_manager
      visit "/#{I18n.default_locale}/billing/plans/#{plan.id}"
      expect(page).to have_css("##{dom_id(yearly, :make_primary_btn)}")
    end
  end

  it 'captures the same plan once the yearly price is primary' do
    yearly.make_primary!
    BetterTogether::CapybaraScreenshotEngine.capture(
      'billing_primary_price_chosen',
      device: :both,
      metadata: screenshot_metadata(flow: 'billing_primary_price_chosen'),
      callouts: [{ id: 'badge', selector: "##{dom_id(yearly, :primary_badge)}", title: 'Primary',
                   avoid_container_selector: 'main',
                   bullets: ['The price a buyer is offered first. Only one price of a kind is primary.'] }]
    ) do
      capybara_login_as_platform_manager
      visit "/#{I18n.default_locale}/billing/plans/#{plan.id}"
      expect(page).to have_css("##{dom_id(yearly, :primary_badge)}")
    end
  end
end
