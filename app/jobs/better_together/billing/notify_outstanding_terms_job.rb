# frozen_string_literal: true

module BetterTogether
  module Billing
    # Tells payers about subscription terms they still have to accept: after an agreement changes (one platform), and
    # daily as a sweep (every platform). Safe to repeat: the notification is sent once per person and agreement version.
    class NotifyOutstandingTermsJob < ApplicationJob
      def perform(platform_id = nil)
        platform = platform_id && BetterTogether::Platform.find_by(id: platform_id)
        return if platform_id && !platform

        Subscriptions::OutstandingTerms.live(platform).select(:id).find_each { |row| notify(row.id) }
      end

      private

      def notify(term_id)
        term = SubscriptionTerm.find(term_id)
        Subscriptions::OutstandingTerms.notify(term) if HostedBilling.permits?(term.platform, :billing)
      rescue StandardError => e
        Rails.logger.error("[billing] could not check the terms of #{term_id}: #{e.class}")
        BetterTogether.report_error(e, context: { job: self.class.name, term_id: })
      end
    end
  end
end
