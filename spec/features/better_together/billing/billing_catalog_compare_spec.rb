# frozen_string_literal: true

require 'rails_helper'

# The plan comparison table on the public catalog, read by a visitor who has not signed in: it is a real table,
# it passes an axe scan (WCAG 2.2 AA) wide and at phone width, and a plan's button in it starts that plan's checkout.
RSpec.describe 'Billing catalog plan comparison', :accessibility, :js, :skip_host_setup, retry: 0 do
  include_context 'with entitlement fixtures'
  include_context 'with billing switched on'

  let(:wcag_tags) { %i[wcag2a wcag2aa wcag21a wcag21aa wcag22aa] }
  let(:locale) { I18n.default_locale }
  let(:free_attrs) { { processor: nil, processor_price_id: nil, processor_product_id: nil, amount_cents: 0, accepted_payment_methods: [] } }
  let!(:friend) { create(:better_together_billing_plan, listed: true, name: 'Friend', **free_attrs) }

  before do
    configure_host_platform
    Capybara.reset_sessions!
    sub_plan.update!(listed: true, name: 'Supporting member')
    visit "/#{locale}/billing/catalog"
    page.find('#billing-catalog-compare', wait: 10)
  end

  after { page.driver.browser.manage.window.resize_to(1400, 1000) }

  def dom_id(*) = ActionView::RecordIdentifier.dom_id(*)

  def scan
    expect(page).to be_axe_clean.within('#billing-catalog-compare').according_to(*wcag_tags)
  end

  it 'is a table with a caption, a column per plan and a row per fact', :aggregate_failures do
    within '#billing-catalog-compare table' do
      expect(page).to have_css('caption', text: 'Plans side by side', visible: :all)
      expect(page).to have_css('thead th[scope="col"]', count: 2)
      expect(page).to have_css('tbody th[scope="row"]', text: 'Price')
      expect(page).to have_css("##{dom_id(friend, :compare_price)}", text: 'Free')
      expect(page).to have_css("##{dom_id(sub_plan, :compare_price)}", text: 'a month')
    end
  end

  it 'passes an axe scan at desktop width' do # rubocop:disable RSpec/NoExpectationExample
    page.driver.browser.manage.window.resize_to(1400, 1000)
    scan
  end

  it 'passes an axe scan at phone width and keeps the table inside its own scroll area', :aggregate_failures do
    page.driver.browser.manage.window.resize_to(320, 800)
    scan
    wide = page.evaluate_script(<<~JS)
      Array.from(document.querySelectorAll('#billing-catalog-compare, #billing-catalog-compare *')).filter((el) => el.getBoundingClientRect().right > document.documentElement.clientWidth + 1 && !el.closest('.table-responsive') && getComputedStyle(el).position !== 'fixed').slice(0, 5).map((el) => el.tagName + '#' + el.id + '.' + el.className)
    JS
    expect(wide).to eq([])
  end

  it 'does not let a wide table drag the whole page sideways', :aggregate_failures do
    ['Community supporter', 'Sustaining member'].each do |name|
      create(:better_together_billing_plan, listed: true, name:, **free_attrs)
    end
    page.driver.browser.manage.window.resize_to(390, 844)
    visit "/#{locale}/billing/catalog"
    page.find('#billing-catalog-compare', wait: 10)
    # A hidden label escapes a scroll area that is not positioned.
    expect(page.evaluate_script('document.documentElement.scrollWidth - document.documentElement.clientWidth')).to be <= 1
  end

  it 'starts that plan\'s checkout from its column' do
    click_link 'Subscribe Supporting member', id: dom_id(sub_plan, :compare_buy)

    expect(page).to have_current_path(%r{/users/sign-in}, wait: 10)
  end
end
