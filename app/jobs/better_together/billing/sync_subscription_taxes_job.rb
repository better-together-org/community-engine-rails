# frozen_string_literal: true

module BetterTogether
  module Billing
    # Brings the tax processors bill on their subscriptions into line with Community Engine's rates, so a change
    # applies from the next invoice. Run when tax settings change (one platform) and daily (all), for rates that start
    # on a date. A sweep: the only cross-tenant read, acting on one platform at a time.
    class SyncSubscriptionTaxesJob < ApplicationJob
      def perform(platform_id = nil)
        ids = platform_id ? [platform_id] : BetterTogether::Billing::SubscriptionTerm.distinct.pluck(:platform_id)
        BetterTogether::Platform.where(id: ids).find_each do |platform|
          Subscriptions::SyncTaxes.call(platform:, apply: true)
        end
      end
    end
  end
end
