# frozen_string_literal: true

require 'rails_helper'

# While a renewal is unpaid the pages show the date paid up to, not the end of the period the vendor has moved on to.
RSpec.describe 'Billing past due subscription DOM contract', type: :request do # rubocop:disable RSpec/DescribeClass
  include_context 'with subscription fixtures'
  include_context 'with billing switched on'

  let(:locale) { I18n.default_locale }
  let(:buyer_user) { create(:better_together_user, :confirmed) }
  let(:buyer) { buyer_user.person }
  let(:term) { start_subscription }

  before do
    term.pay_subscription.update_columns( # rubocop:disable Rails/SkipsModelValidations
      type: 'Pay::Subscription', status: 'past_due', current_period_start: Time.utc(2027, 2, 28, 15),
      current_period_end: Time.utc(2027, 3, 31, 15)
    )
    sign_in buyer_user
  end

  def text_of(id) = Nokogiri::HTML(response.body).at_css("##{id}").text

  it 'shows the paid-up date on the subscription page', :aggregate_failures do
    get "/#{locale}/billing/subscriptions/#{term.id}"

    expect(text_of('subscription-through')).to include('February 28, 2027').and(satisfy { |t| !t.include?('March') })
  end

  it 'shows no paid-up date once unpaid, when the vendor has moved past several renewals', :aggregate_failures do
    term.pay_subscription.update_columns(status: 'unpaid') # rubocop:disable Rails/SkipsModelValidations

    get "/#{locale}/billing/subscriptions/#{term.id}"

    expect(text_of('subscription-through')).to include('—')
  end

  it 'shows the status instead of a renewal date on the billing page' do
    get "/#{locale}/billing"

    expect(text_of(ActionView::RecordIdentifier.dom_id(term, :hub))).not_to include('March')
  end
end
