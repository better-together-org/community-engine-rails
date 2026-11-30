# frozen_string_literal: true

require 'rails_helper'

# In a real browser, as the steward: making a free and a paid plan, editing one and listing and unlisting it, and a price form that offers
# only the currencies the platform has enabled, starting on the primary one.
RSpec.describe 'Billing plan setup', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers

  include_context 'with a fully configured billing platform'

  let(:plan_name) { 'Garden supporter' }

  before do
    Current.platform = host_platform
    host_platform.update!(billing_currency_settings: { 'enabled' => %w[CAD EUR], 'primary' => 'EUR' })
    sign_in_as(:steward)
  end

  after do
    host_platform.reload.update!(billing_currency_settings: {})
    Current.platform = nil
  end

  def open_new_plan_form
    visit_billing('plans/new')
    expect(page).to have_css('#billing-plan-currency-select select', visible: :all, wait: 10)
    expect(page).to have_css('#billing-plan-currency-select .ss-main', wait: 5)
  end

  # The interval picker is exercised by plan_form_lookups_spec; here the choice is set on the select itself, because its
  # list reloads as it opens and can close under a click.
  def choose_interval(value)
    expect(page).to have_css('#billing-plan-interval-select .ss-main', wait: 10)
    page.execute_script(<<~JS)
      var select = document.getElementById('billing_plan_billing_interval');
      var control = window.Stimulus.getControllerForElementAndIdentifier(select, 'better_together--slim-select');
      control.slimSelect.setData([{ text: #{value.to_json}, value: #{value.to_json} }]);
      control.slimSelect.setSelected(#{value.to_json});
    JS
    expect(page).to have_css("#billing_plan_billing_interval option[value='#{value}']:checked", visible: :all)
  end

  def wait_for_plan(identifier)
    Timeout.timeout(15) { sleep 0.2 until host_platform.billing_plans.exists?(identifier:) }
  end

  def fill_plan(identifier:, amount:, processor: nil)
    fill_in 'billing_plan[identifier]', with: identifier
    find('[id$="-name_en"]', match: :first).set(plan_name)
    select processor, from: 'billing_plan_processor' if processor
    choose_interval('month')
    fill_in 'billing_plan_amount', with: amount
    check 'billing_plan_listed' if page.has_unchecked_field?('billing_plan_listed', wait: 1)
  end

  it 'offers only the enabled currencies and starts on the primary one (B15)', :aggregate_failures do
    open_new_plan_form
    expect(page).to have_select('billing_plan_currency', selected: 'EUR', visible: :all)

    find('#billing-plan-currency-select .ss-main').click
    expect(page).to have_css('.ss-content .ss-option', text: 'CAD', wait: 10)
    expect(page.all('.ss-content .ss-option').map(&:text).compact_blank).to match_array(%w[CAD EUR])
  end

  it 'makes a free plan and a paid plan (E5)', :aggregate_failures do
    open_new_plan_form
    fill_plan(identifier: 'garden-free', amount: '0')
    click_button 'billing-plan-submit'
    wait_for_plan('garden-free')

    open_new_plan_form
    fill_plan(identifier: 'garden-paid', amount: '12.50', processor: 'fake')
    click_button 'billing-plan-submit'
    wait_for_plan('garden-paid')

    expect(host_platform.billing_plans.find_by!(identifier: 'garden-free').amount_cents).to eq(0)
    paid = host_platform.billing_plans.find_by!(identifier: 'garden-paid')
    expect([paid.amount_cents, paid.currency, paid.billing_interval]).to eq([1250, 'EUR', 'month'])
  end

  it 'edits a plan and lists and unlists it (E6)', :aggregate_failures do
    visit_billing("plans/#{monthly_plan.id}/edit")
    expect(page).to have_css('#billing-plan-form', wait: 10)
    find('[id$="-name_en"]', match: :first).set('Renamed supporter')
    uncheck 'billing_plan_listed'
    click_button 'billing-plan-submit'
    expect(page).to have_css('.alert', wait: 10)
    expect(monthly_plan.reload).to have_attributes(name: 'Renamed supporter', listed: false)

    visit_billing("plans/#{monthly_plan.id}/edit")
    check 'billing_plan_listed'
    click_button 'billing-plan-submit'
    expect(page).to have_css('.alert', wait: 10)
    expect(monthly_plan.reload).to be_listed

    visit_billing('plans')
    expect(page).to have_css("##{ActionView::RecordIdentifier.dom_id(monthly_plan)}", text: 'Renamed supporter')
    expect_axe_clean
  end
end
