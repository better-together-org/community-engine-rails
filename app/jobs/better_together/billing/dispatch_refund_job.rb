# frozen_string_literal: true

module BetterTogether
  module Billing
    # Sends one pending refund to its processor, off the request thread. The argument is the refund id only. Safe to
    # repeat: the refund carries its own idempotency key, and one already sent or settled is left alone.
    class DispatchRefundJob < ApplicationJob
      discard_on ActiveRecord::RecordNotFound
      retry_on StandardError, wait: :polynomially_longer, attempts: 5

      def perform(refund_id)
        Refunds::Dispatch.call(Refund.find(refund_id))
      end
    end
  end
end
