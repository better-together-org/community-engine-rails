# frozen_string_literal: true

require 'rails_helper'

# A buyer asks for the receipt of a paid order to be emailed to them again.
RSpec.describe BetterTogether::Billing::OrderReceiptsController do
  include_context 'with offline payment fixtures'
  include_context 'with billing switched on'

  let(:locale) { :en }
  let(:order) { place_offline('cash') }

  def receipt_path(record = order) = better_together.billing_order_receipt_path(record, locale:)
  def order_path(record = order) = better_together.billing_order_path(record, locale:)

  def pay!
    transition.receive(offline_for(order), by: steward)
    order.reload
  end

  def kinds_sent = BetterTogether::Billing::NotificationReceipt.where(kind: 'receipt_resent').count

  it 'sends a visitor to sign in and sends nothing' do
    pay!
    post receipt_path

    expect(response).to have_http_status(:found)
    expect(kinds_sent).to eq(0)
  end

  context 'when signed in as the buyer' do
    before { sign_in buyer_user }

    it 'offers nothing on an order that is not paid, and refuses a post' do
      get order_path
      expect(response.body).not_to include('billing-order-resend-receipt-btn')

      post receipt_path
      expect(kinds_sent).to eq(0)
    end

    it 'emails the receipt to the buyer only, once within the window' do
      pay!
      get order_path
      expect(response.body).to include('billing-order-resend-receipt-btn')

      post receipt_path
      post receipt_path

      expect(response).to redirect_to_billing_screen(order_path)
      expect(kinds_sent).to eq(1)
    end

    it 'counts the ten minutes from the last send, not from a clock boundary, and sends again after them' do
      pay!
      travel_to(Time.zone.parse('2026-11-28 12:09:59')) { post receipt_path }
      travel_to(Time.zone.parse('2026-11-28 12:10:01')) { post receipt_path }
      expect(kinds_sent).to eq(1)

      travel_to(Time.zone.parse('2026-11-28 12:20:00')) { post receipt_path }
      expect(kinds_sent).to eq(2)
    end

    it 'is a 404 for someone else\'s order' do
      pay!
      order.update_columns(buyer_id: create(:better_together_person).id)

      post receipt_path

      expect(response).to have_http_status(:not_found)
      expect(kinds_sent).to eq(0)
    end
  end
end
