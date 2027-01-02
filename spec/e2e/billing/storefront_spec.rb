# frozen_string_literal: true

require 'rails_helper'

# What a visitor who is not signed in sees, and how they get to checkout.
RSpec.describe 'Billing e2e: storefront', :js, :no_auth, :skip_host_setup, retry: 0, type: :feature do # rubocop:disable RSpec/DescribeClass
  include_context 'with a billing e2e world'

  before do |example|
    skip 'this app is private: a visitor is sent to sign in' if example.metadata[:public_catalog] && !target.public_catalog?
  end

  # A visitor can only read the catalog of a public platform.
  around do |example|
    next example.run unless BetterTogether::E2E::Target.current.local?

    platform = configure_host_platform
    was = platform.privacy
    platform.update!(privacy: 'public')
    example.run
  ensure
    platform&.update!(privacy: was) if was
  end

  it 'shows a visitor the listed plans, their prices and a product', :aggregate_failures, :public_catalog, story: %w[1.1 1.2 P12] do
    visit_catalog_signed_out

    expect(page).to have_css('#billing-catalog-plans', text: cash_plan)
    expect(page).to have_css('#billing-catalog-plans', text: free_plan_name)
    expect(page).to have_css('#billing-catalog-plans', text: /\$\s?\d/)
    within('#billing-catalog-products') { click_link extra_name, match: :first }
    expect(page).to have_css('#billing-catalog-product-page', text: extra_name, wait: 20)
  end

  it 'does not show a visitor an unlisted plan', :public_catalog, story: %w[P12 1.1] do
    sign_in_to_target(steward_account)
    hidden = create_plan(amount: '7.00', listed: false)

    visit_catalog_signed_out
    expect(page).to have_css('#billing-catalog-plans', text: cash_plan)
    expect(page).to have_no_text(hidden)
  end

  it 'asks a visitor to sign in only to buy, then brings them back to checkout', :aggregate_failures, :public_catalog, story: %w[1.2] do
    member = buyer_account
    visit_catalog_signed_out
    find('article.billing-catalog-plan', text: cash_plan, match: :first).find("a[href*='checkout'], [id^='buy_']", match: :first).click
    expect(page).to have_current_path(%r{/users/sign-in}, wait: 20)

    fill_in 'user[email]', with: member.email
    fill_in 'user[password]', with: member.password
    find('form#new_user [type=submit]').click
    expect(page).to have_current_path(%r{/billing/checkout/new}, wait: 30)
  end
end
