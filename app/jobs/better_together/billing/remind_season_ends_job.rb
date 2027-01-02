# frozen_string_literal: true

module BetterTogether
  module Billing
    # Tells the buyer of a term that will not renew (a one-time season, or a yearly date-based term set to stop) that it ends,
    # a week and a day before. Each stage is sent once however often this runs (the dedupe key names the term and the stage).
    # A maintenance sweep: the only cross-tenant read, acting on one record at a time. A suspended hosted platform is skipped.
    class RemindSeasonEndsJob < ApplicationJob
      STAGES = { 'week' => 7.days, 'day' => 1.day }.freeze

      def perform
        BetterTogether::Billing::SubscriptionTerm.local.joins(:price).merge(BetterTogether::Billing::Price.where(term_end_kind: 'fixed_date'))
                                                 .select(:id).find_each { |row| remind(row.id) }
      end

      private

      def remind(term_id)
        term = BetterTogether::Billing::SubscriptionTerm.find(term_id)
        return unless BetterTogether::Billing::HostedBilling.permits?(term.platform, :billing)

        stage = stage_for(term.pay_subscription)
        return unless stage

        BetterTogether::Billing::Notifications.deliver('season_ending', subject: term, dedupe_key: "season-ending:#{term.id}:#{stage}")
      rescue StandardError => e
        Rails.logger.error("[billing] could not remind about the end of #{term_id}: #{e.class}")
        BetterTogether.report_error(e, context: { job: self.class.name, term_id: })
      end

      # The tightest stage reached by a running subscription that has an end date still ahead.
      def stage_for(subscription)
        ends_at = subscription.ends_at
        return unless subscription.status == 'active' && ends_at&.future?

        left = ends_at - Time.current
        STAGES.select { |_, within| left <= within }.min_by { |_, within| within }&.first
      end
    end
  end
end
