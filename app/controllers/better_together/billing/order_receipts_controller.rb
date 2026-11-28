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
        resend unless recently_sent?
        redirect_to billing_order_path(@order, locale: I18n.locale), notice: t('better_together.billing.order_receipts.sent')
      end

      private

      # Each request has its own key (to the second, so a double click is one), and the cooldown is counted back from the last send.
      def resend
        Notifications.deliver('receipt_resent', subject: @order, dedupe_key: "#{receipt_key_prefix}#{Time.current.to_i}")
      end

      def recently_sent?
        sent = NotificationReceipt.arel_table
        NotificationReceipt.where(kind: 'receipt_resent', platform_id: @order.platform_id, recipient_id: current_user.person.id)
                           .where(sent[:dedupe_key].matches("#{receipt_key_prefix}%")).where(sent[:created_at].gt(WINDOW.ago)).exists?
      end

      def receipt_key_prefix = "resend:#{@order.id}:"

      def set_order
        @order = billing_owner.billing_orders.bought_by(current_user.person).find(params[:order_id])
      end
    end
  end
end
