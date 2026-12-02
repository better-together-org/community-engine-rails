# frozen_string_literal: true

require 'rails_helper'

# Story 4.10: a buyer gives up an order nothing has been paid toward; once money is held, only a steward returns it.
RSpec.describe 'A buyer cancelling their own order' do # rubocop:disable RSpec/DescribeClass
  include_context 'with offline payment fixtures'
  include_context 'with billing switched on'

  let(:locale) { :en }
  let(:order) { place_offline('cash') }

  def order_path(record = order) = better_together.billing_order_path(record, locale:)
  def cancel_path(record = order) = better_together.cancel_billing_order_path(record, locale:)

  it 'sends a visitor to sign in and leaves the order alone' do
    post cancel_path

    expect(response).to have_http_status(:found)
    expect(order.reload).to be_awaiting_payment
  end

  context 'when signed in as the buyer' do
    before { sign_in buyer_user }

    it 'offers the button and cancels, releasing what the order held' do
      get order_path
      expect(response.body).to include('billing-order-cancel-btn')

      post cancel_path

      expect(response).to redirect_to_billing_screen(better_together.billing_orders_path(locale:))
      expect(order.reload).to be_cancelled
    end

    it 'offers nothing once the order is cancelled, and a second post changes nothing' do
      post cancel_path
      get order_path
      expect(response.body).not_to include('billing-order-cancel-btn')

      post cancel_path
      expect(order.reload).to be_cancelled
    end

    it 'refuses once the seller has received the payment' do
      transition.receive(offline_for(order), by: steward)

      get order_path
      expect(response.body).not_to include('billing-order-cancel-btn')

      post cancel_path
      expect(order.reload).not_to be_cancelled
    end

    it 'is a 404 for someone else\'s order' do
      other = place_offline('cash')
      other.update_columns(buyer_id: create(:better_together_person).id)

      post cancel_path(other)

      expect(response).to have_http_status(:not_found)
      expect(other.reload).to be_awaiting_payment
    end
  end
end
