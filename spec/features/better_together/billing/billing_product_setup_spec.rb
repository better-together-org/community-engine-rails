# frozen_string_literal: true

require 'rails_helper'

# In a real browser, as the steward: making a product, and adding, changing and removing what it grants (a feature, a role and storage).
RSpec.describe 'Billing product setup', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers

  include_context 'with a fully configured billing platform'

  before do
    Current.platform = host_platform
    sign_in_as(:steward)
  end

  after { Current.platform = nil }

  def fill_product(identifier:, name:)
    fill_in 'billing_product[identifier]', with: identifier
    find('[id$="-name_en"]', match: :first).set(name)
  end

  it 'makes a product that is used up, and one that runs for a fixed term (E8)', :aggregate_failures do
    visit_billing('products/new')
    expect(page).to have_css('#billing-product-form', wait: 10)
    fill_product(identifier: 'seed-pack', name: 'Seed pack')
    choose 'billing-product-lifetime-until-used'
    check 'billing_product_listed'
    click_button 'billing-product-submit'
    expect(page).to have_css('.alert', wait: 10)

    visit_billing('products/new')
    expect(page).to have_css('#billing-product-form', wait: 10)
    fill_product(identifier: 'season-pass', name: 'Season pass')
    choose 'billing-product-lifetime-fixed-term'
    fill_in 'billing-product-term-length', with: '3'
    select 'month', from: 'billing-product-term-unit'
    click_button 'billing-product-submit'
    expect(page).to have_css('.alert', wait: 10)

    expect(host_platform.billing_products.find_by!(identifier: 'seed-pack')).to have_attributes(lifetime: 'until_used', listed: true)
    pass = host_platform.billing_products.find_by!(identifier: 'season-pass')
    expect(pass).to have_attributes(lifetime: 'fixed_term', term_length: 3, term_unit: 'month')
    visit_billing('products')
    expect(page).to have_css('#billing-products-table', text: 'Season pass')
    expect_axe_clean
  end

  it 'adds, changes and removes the things a product grants (E9)', :aggregate_failures do
    visit_billing("products/#{guide_product.id}")
    expect(page).to have_css("##{ActionView::RecordIdentifier.dom_id(guide_product, :grants)}", wait: 10)
    grants = "##{ActionView::RecordIdentifier.dom_id(guide_product, :grants_list)}"

    click_and_confirm('#billing-grant-feature-btn')
    expect(page).to have_css("#{grants} li", count: 1, wait: 10)

    click_and_confirm('#billing-grant-role-btn')
    expect(page).to have_css("#{grants} li", count: 2, wait: 10)

    if page.has_css?('#billing-grant-storage-form', wait: 1)
      click_and_confirm('#billing-grant-storage-btn')
      expect(page).to have_css("#{grants} li", count: 3, wait: 10)
    end

    count = page.all("#{grants} li").size
    click_and_confirm("#{grants} li:first-child [id^='remove_btn']")
    expect(page).to have_css("#{grants} li", count: count - 1, wait: 10)
    expect_axe_clean(within: "##{ActionView::RecordIdentifier.dom_id(guide_product, :grants)}")
  end
end
