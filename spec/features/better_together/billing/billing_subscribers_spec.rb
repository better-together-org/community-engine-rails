# frozen_string_literal: true

require 'rails_helper'

# In a real browser, as the steward looking at a subscriber: covering a period without payment, ending at the close of the
# period and taking that back, moving to the plan's current price, and giving more time to one that has gone unpaid.
RSpec.describe 'Billing subscribers', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper

  include_context 'with a fully configured billing platform'

  let(:term) { BetterTogether::Billing::SubscriptionTerm.order(:created_at).last }

  before do
    Current.platform = host_platform
    activate_subscription
    sign_in_as(:steward)
    visit_billing('subscribers')
  end

  after { Current.platform = nil }

  def open_subscriber
    expect(page).to have_css('#billing-subscribers-table', wait: 10)
    expect_axe_clean
    click_link 'View', match: :first
    expect(page).to have_css("##{ActionView::RecordIdentifier.dom_id(term, :subscriber_page)}", wait: 10)
  end

  # A steward's action sends them back to the billing overview; go on from the subscriber's page.
  def back_to_subscriber
    visit_billing("subscribers/#{term.id}")
    expect(page).to have_css("##{ActionView::RecordIdentifier.dom_id(term, :subscriber_page)}", wait: 10)
  end

  def notice(key) = I18n.t("better_together.billing.subscribers.#{key}")

  it 'covers a period without payment (F2)', :aggregate_failures do
    open_subscriber
    click_and_confirm('#subscriber-waive-btn')
    expect(page).to have_css('.alert', text: notice('waived'), wait: 10)
    expect(term.periods.where(status: 'waived').count).to eq(1)
  end

  it 'ends at the close of the period and takes that back (F2)', :aggregate_failures do
    open_subscriber
    click_and_confirm('#subscriber-cancel-btn')
    expect(page).to have_css('.alert', text: notice('cancelled'), wait: 10)
    expect(term.pay_subscription.reload.ends_at).to be_present
    back_to_subscriber
    expect(page).to have_css('#subscriber-resume-btn')

    click_and_confirm('#subscriber-resume-btn')
    expect(page).to have_css('.alert', text: notice('resumed'), wait: 10)
    expect(term.pay_subscription.reload.ends_at).to be_nil
  end

  it 'gives a subscriber who has gone unpaid more time (F2)', :aggregate_failures do
    term.pay_subscription.update!(status: :past_due)
    term.update!(grace_ends_at: 2.days.from_now)
    open_subscriber
    expect(page).to have_css('#subscriber-grace')
    fill_in 'subscriber-extend-days', with: '10'
    before_grace = term.reload.grace_ends_at
    accept_confirm { click_button 'subscriber-extend-btn' }
    expect(page).to have_css('.alert', text: notice('grace_extended'), wait: 10)
    expect(term.reload.grace_ends_at).to be > before_grace
  end

  it 'moves a subscriber to the current price after the plan is repriced (F3)', :aggregate_failures do
    monthly_plan.prices.active.find_each(&:archive!)
    create(:better_together_billing_price, product: monthly_plan, platform: host_platform, kind: 'recurring', interval: 'month',
                                           currency: 'CAD', amount_cents: 1500)
    visit_billing('subscribers')
    open_subscriber
    expect(term.reload.unit_amount_cents).to eq(1000)
    click_and_confirm('#subscriber-price-btn')
    expect(page).to have_css('.alert', text: notice('price_moved'), wait: 10)
    expect(term.reload.unit_amount_cents).to eq(1500)
    expect(page).to have_no_css('#subscriber-price-btn')
  end
end
