# frozen_string_literal: true

module BetterTogether
  module Billing
    # The buyer asks for the receipt of a paid order to be emailed to them again. It goes only to the buyer, at the address
    # the order was placed with, and asking again within ten minutes sends nothing more.
    class OrderReceiptsController < ApplicationController
      include OwnerScoped

      WINDOW = 10.minutes

      before_action :set_order
      after_action :verify_authorized

      def create
        authorize @order, :resend_receipt?
        Notifications.deliver('receipt_resent', subject: @order, dedupe_key: "resend:#{@order.id}:#{Time.current.to_i / WINDOW}")
        redirect_to billing_order_path(@order, locale: I18n.locale), notice: t('better_together.billing.order_receipts.sent')
      end

      private

      def set_order
        @order = billing_owner.billing_orders.bought_by(current_user.person).find(params[:order_id])
      end
    end
  end
end
