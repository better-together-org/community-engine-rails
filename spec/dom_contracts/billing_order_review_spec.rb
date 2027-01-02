# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the steward's notice on an order charged differently than worked out
# (spec/docs_screenshots/better_together/billing_order_review_spec.rb targets these identifiers).
RSpec.describe 'Billing order review DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  include_context 'with orders fixtures'
  include_context 'with billing switched on'

  let(:buyer) { BetterTogether::User.find_by!(email: 'manager@example.test').person }
  let!(:order) { place_order }
  let(:notice) { "##{ActionView::RecordIdentifier.dom_id(order, :review)}" }

  def show(path = 'sales') = get("/#{I18n.default_locale}/billing/#{path}/#{order.id}")

  it 'shows a steward what was charged and what was worked out', :aggregate_failures do
    order.update!(review_reason: 'charge_mismatch', calculated_total_cents: 3449, calculated_tax_cents: 449)

    show

    expect(Capybara.string(response.body)).to have_css(notice, text: '34.49')
  end

  it 'shows nothing on an order that was charged as worked out' do
    show

    expect(Capybara.string(response.body)).to have_no_css(notice)
  end
end
