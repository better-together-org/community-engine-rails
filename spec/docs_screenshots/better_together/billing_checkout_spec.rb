# frozen_string_literal: true

require 'rails_helper'

# Not run in normal CI (needs RUN_DOCS_SCREENSHOTS=1 and a browser):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/billing_checkout_spec.rb'
# The identifiers it targets are locked by spec/dom_contracts/billing_checkout_spec.rb.
RSpec.describe 'Documentation screenshots for checkout and purchase terms', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers
  include BetterTogether::BillingAddressHelpers

  include_context 'with orders fixtures'
  include_context 'with builtin billing processors'
  include_context 'with billing switched on'

  let(:cash_plan) do
    create(:better_together_billing_price, product: create(:better_together_billing_product, platform: host_platform, name: 'Garden plot'),
                                           currency: 'USD', amount_cents: 2500)
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    host_platform.billing_processor_settings.create!(processor: 'cash', enabled: true, acknowledge: true,
                                                     settings: { 'instructions' => 'At the hall' })
    purchase_agreements_for(host_platform)
  end

  after { Current.platform = nil }

  def screenshot_metadata(flow:)
    { locale: I18n.default_locale, role: 'platform_manager', feature_set: 'billing_checkout', flow:,
      source_spec: self.class.metadata[:file_path] }
  end

  def visit_billing(path)
    capybara_login_as_platform_manager
    visit "/#{I18n.default_locale}/billing/#{path}"
  end

  # The address comes first, so the screens after it are reached with one chosen.
  def manager_address_id = create_billing_address_for(BetterTogether::User.find_by!(email: 'manager@example.test').person).id

  it 'captures choosing how to pay' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'billing_checkout_methods',
      device: :both,
      metadata: screenshot_metadata(flow: 'billing_checkout_methods'),
      callouts: [{ id: 'methods', selector: '#billing-checkout-methods', title: 'Ways to pay',
                   bullets: ['A method that is not available says why.'] },
                 { id: 'hint', selector: '#billing-checkout-continue-hint', title: 'What comes next',
                   bullets: ['Until a way is chosen, a hint says Continue leads to the agreements.'] }],
      narrative: {
        title: 'Checkout: how to pay',
        audience: %w[member],
        journey_step: 'As a member, I choose how I want to pay.',
        callouts: [{ id: 'methods', title: 'Choose a method', description: 'Only ways the seller has switched on can be chosen.' }],
        accessibility_notes: 'Options are radio buttons with labels. A buyer sees only usable ways; stewards also see the rest, explained.'
      }
    ) do
      visit_billing("checkout/new?price_id=#{cash_plan.id}&billing_address_id=#{manager_address_id}")
      expect(page).to have_css('#billing-checkout-methods')
      scroll_to(find('#billing-checkout-methods'), align: :center)
    end
  end

  it 'captures reviewing and accepting the agreements before placing the order' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'billing_checkout_agreements',
      device: :both,
      metadata: screenshot_metadata(flow: 'billing_checkout_agreements'),
      callouts: [{ id: 'review', selector: '#billing-agreement-review', title: 'Review and accept',
                   bullets: ['The purchase terms and the terms that come with this way of paying.'] },
                 { id: 'place', selector: '#billing-checkout-place-btn', title: 'Place order',
                   bullets: ['Nothing is placed until every agreement is accepted.'] }]
    ) do
      visit_billing("checkout/new?price_id=#{cash_plan.id}&payment_method=cash&billing_address_id=#{manager_address_id}")
      scroll_to(find('#billing-checkout-summary'), align: :top)
      expect(page).to have_css('#billing-checkout-place-btn')
    end
  end

  it 'captures checking out a free plan, with no way of paying to choose' do
    free_plan = create(:better_together_billing_price,
                       product: create(:better_together_billing_product, platform: host_platform, name: 'Community membership'),
                       currency: 'USD', amount_cents: 0)

    BetterTogether::CapybaraScreenshotEngine.capture(
      'billing_checkout_free_plan',
      device: :both,
      metadata: screenshot_metadata(flow: 'billing_checkout_free_plan'),
      callouts: [{ id: 'place', selector: '#billing-checkout-place-btn', title: 'Get it free',
                   bullets: ['Nothing to pay, tax or address.'] }],
      narrative: {
        title: 'Checkout: a free plan',
        audience: %w[member],
        journey_step: 'As a member, I accept the agreements and take a free plan; I am not asked how to pay or for a billing address.',
        callouts: [{ id: 'place', title: 'Get it free', description: 'The plan starts at once; nothing is charged.' }],
        accessibility_notes: 'The agreements are labelled checkboxes; there is no payment method step.'
      }
    ) do
      visit_billing("checkout/new?price_id=#{free_plan.id}")
      scroll_to(find('#billing-checkout-summary'), align: :top)
      expect(page).to have_css('#billing-checkout-place-btn')
      expect(page).to have_no_css('#billing-checkout-methods')
    end
  end

  it 'captures the steward\'s purchase terms and the readiness checklist' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'billing_purchase_terms',
      device: :both,
      metadata: screenshot_metadata(flow: 'billing_purchase_terms'),
      callouts: [{ id: 'checklist', selector: '#billing-readiness-checklist', title: 'Ready to sell?',
                   bullets: ['Draft agreements keep the platform from selling until they are reviewed and set to active.'] },
                 { id: 'table', selector: '#billing-agreement-requirements-table', title: 'Requirements',
                   bullets: ['Defaults apply to everything; a plan or a payment method can add its own.'] }]
    ) do
      visit_billing('agreement_requirements')
      expect(page).to have_css('#billing-readiness-checklist')
    end
  end

  it 'captures the form for adding a purchase terms requirement' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'billing_purchase_terms_form',
      device: :both,
      metadata: screenshot_metadata(flow: 'billing_purchase_terms_form'),
      callouts: [{ id: 'form', selector: '#billing-agreement-requirement-form', title: 'Add a requirement',
                   avoid_container_selector: '#billing-agreement-requirement-form',
                   bullets: ['Each field is labelled, so a screen reader announces what it sets.'] }]
    ) do
      visit_billing('agreement_requirements')
      expect(page).to have_css('#billing-requirement-agreement')
      scroll_to(find('#billing-agreement-requirement-form'), align: :top)
    end
  end
end
