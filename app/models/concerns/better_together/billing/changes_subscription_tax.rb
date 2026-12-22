# frozen_string_literal: true

module BetterTogether
  module Billing
    # A change to what tax applies is passed on to the subscriptions a processor bills.
    module ChangesSubscriptionTax
      extend ActiveSupport::Concern

      included do
        after_commit :sync_subscription_taxes
      end

      private

      def sync_subscription_taxes
        SyncSubscriptionTaxesJob.perform_later(platform_id) if platform_id
      end
    end
  end
end
