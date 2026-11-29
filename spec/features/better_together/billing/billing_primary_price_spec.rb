# frozen_string_literal: true

require 'rails_helper'

# In a real browser: a steward marks a plan's yearly price primary, and checkout then sells that price instead of the older monthly one.
RSpec.describe 'Billing primary price', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers

  include_context 'with orders fixtures'
  include_context 'with builtin billing processors'
  include_context 'with billing switched on'

  let(:locale) { I18n.default_locale }
  let!(:plan) do
    create(:better_together_billing_plan, :unlinked, processor: nil, accepted_payment_methods: %w[cash], billing_interval: 'month',
                                                     name: 'Primary supporter', currency: 'USD', amount_cents: 1000, listed: true)
  end
  let!(:monthly) { plan.current_price }
  let!(:yearly) do
    create(:better_together_billing_price, product: plan, platform: plan.platform, kind: 'recurring', interval: 'year',
                                           amount_cents: 10_000, currency: 'USD')
  end

  before do
    Current.platform = host_platform
    host_platform.billing_processor_settings.find_or_create_by!(processor: 'cash') do |setting|
      setting.assign_attributes(enabled: true, acknowledge: true, settings: { 'instructions' => 'At the hall' })
    end
  end

  after { Current.platform = nil }

  def dom_id(*) = ActionView::RecordIdentifier.dom_id(*)

  it 'sells the oldest price until a steward makes the yearly one primary, then sells that', :aggregate_failures do
    capybara_login_as_platform_manager
    visit "/#{locale}/billing/checkout/new?plan_id=#{plan.id}"
    expect(page).to have_content('$10.00', wait: 10)

    visit "/#{locale}/billing/plans/#{plan.id}"
    expect(page).to have_css("##{dom_id(yearly, :make_primary_btn)}", wait: 10)
    expect(page).to have_no_css("##{dom_id(monthly, :primary_badge)}")
    find("##{dom_id(yearly, :make_primary_btn)}").click
    # A save lands on the billing tab of the dashboard, so open the plan page again to see the badge.
    expect(page).to have_content(I18n.t('better_together.billing.prices.made_primary'), wait: 10)
    visit "/#{locale}/billing/plans/#{plan.id}"

    expect(page).to have_css("##{dom_id(yearly, :primary_badge)}", wait: 10)
    expect(page).to have_no_css("##{dom_id(yearly, :make_primary_btn)}")
    expect(page).to be_axe_clean.within('main').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa).skipping('region')

    visit "/#{locale}/billing/checkout/new?plan_id=#{plan.id}"
    expect(page).to have_content('$100.00', wait: 10)
    expect(page).to have_no_content('$10.00')
  end
end
