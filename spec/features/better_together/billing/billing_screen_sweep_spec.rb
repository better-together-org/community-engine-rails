# frozen_string_literal: true

require 'rails_helper'

# Cross-cutting sweep (matrix G1, G2, G3): every billing screen at phone width, in each of the four locales. Each screen must not
# scroll sideways, must show no missing translation, and must pass the WCAG 2.1 AA axe scan.
RSpec.describe 'Billing screen sweep', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers

  include_context 'with a fully configured billing platform'

  let(:wcag) { %i[wcag2a wcag2aa wcag21a wcag21aa] }
  let(:desktop) { [1400, 1400] }

  before { Current.platform = host_platform }

  after do
    page.driver.browser.manage.window.resize_to(*desktop)
    Current.platform = nil
  end

  # Elements that stick out past the right edge of the screen, outside anything that scrolls on its own.
  OFFENDERS_JS = <<~JS # rubocop:disable RSpec/LeakyConstantDeclaration, Lint/ConstantDefinitionInBlock
    Array.from(document.querySelectorAll('body *')).filter(function (el) {
      return el.getBoundingClientRect().right > window.innerWidth + 1 && !el.closest('table');
    }).slice(0, 6).map(function (el) { return el.tagName.toLowerCase() + '#' + el.id + '.' + el.className + '@' + Math.round(el.getBoundingClientRect().right); });
  JS

  def steward_screens
    ['', 'plans', 'plans/new', "plans/#{monthly_plan.id}", "plans/#{monthly_plan.id}/edit", 'products', 'products/new',
     "products/#{guide_product.id}", "products/#{guide_product.id}/edit", 'currencies/edit', 'processor_settings',
     'agreement_requirements', 'promotions', 'promotions/new', 'credit_accounts', 'events', 'sales', 'subscribers',
     'entitlements', 'allowances', 'tax_registrations', 'offline_payments', 'walk_up_sale/new']
  end

  def buyer_screens
    ['', 'catalog', "catalog/#{monthly_plan.id}", "catalog/products/#{guide_product.id}", 'subscriptions', 'orders', 'credit',
     'billing_addresses', 'notification_preferences']
  end

  # Visits each screen and checks it; returns how many it checked.
  def sweep(screens, locale:, width:)
    page.driver.browser.manage.window.resize_to(width, 844)
    screens.count do |tail|
      path = ["/#{locale}/billing", tail.presence].compact.join('/')
      visit path
      expect(page).to have_css('main', wait: 10), "#{path} did not render"
      check_screen(path, locale)
      true
    end
  end

  def check_screen(path, locale)
    expect_no_sideways_scroll(path)
    expect_no_missing_translation(path, locale)
    expect(page).to be_axe_clean.within('main').according_to(*wcag).skipping('region')
  end

  def expect_no_missing_translation(path, locale)
    expect(page).to have_no_css('.translation_missing'), "#{path} (#{locale}) has a missing translation"
    expect(page.text).not_to match(/translation missing|\bbetter_together\.billing\./i), "#{path} (#{locale}) shows a raw key"
  end

  def expect_no_sideways_scroll(path)
    overflow = page.evaluate_script('document.documentElement.scrollWidth - window.innerWidth')
    expect(overflow).to be <= 1, -> { "#{path} scrolls sideways by #{overflow}px: #{page.evaluate_script(OFFENDERS_JS).inspect}" }
  end

  %w[en es fr uk].each do |locale|
    it "fits every screen at phone width in #{locale}", :aggregate_failures do
      sign_in_as(:steward)
      expect(sweep(steward_screens, locale:, width: 390)).to eq(steward_screens.size)
      sign_in_as(:buyer)
      expect(sweep(buyer_screens, locale:, width: 390)).to eq(buyer_screens.size)
    end
  end

  it 'fits the setup screens at the narrowest phone width', :aggregate_failures do
    sign_in_as(:steward)
    expect(sweep(steward_screens, locale: 'en', width: 320)).to eq(steward_screens.size)
  end
end
