# frozen_string_literal: true

module BetterTogether
  module Billing
    module Notifications
      # Who is told what. Each kind lists the audiences that hear about it:
      #
      #   buyer     the person who placed the order
      #   seller    the people who manage billing for the platform that sold it
      #   operator  the same people, for something about how billing itself is working
      #   holder    the person whose store credit it is
      #
      # `critical` kinds are always shown in the app and emailed even to a person who turned
      # emails off: a failed payment, a payment that needs their action, a dispute, a changed
      # payment destination, a broken pipeline. Everything else follows the person's choice.
      module Catalog
        KINDS = {
          'order_placed' => { audiences: %i[buyer seller] },
          'order_paid' => { audiences: %i[buyer seller] },
          'order_part_received' => { audiences: %i[buyer seller] },
          'order_partial_stalled' => { audiences: %i[buyer seller] },
          'order_cancelled' => { audiences: %i[buyer seller] },
          'order_expired' => { audiences: %i[buyer seller] },
          'receipt_resent' => { audiences: %i[buyer], critical: true },
          'payment_succeeded' => { audiences: %i[buyer] },
          'payment_failed' => { audiences: %i[buyer], critical: true },
          'payment_action_required' => { audiences: %i[buyer], critical: true },
          'refund_issued' => { audiences: %i[buyer seller] },
          'refund_recorded' => { audiences: %i[buyer] },
          'refund_requested' => { audiences: %i[buyer seller] },
          'refund_request_decided' => { audiences: %i[buyer] },
          'refund_failed' => { audiences: %i[operator], critical: true },
          'payment_orphaned' => { audiences: %i[operator], critical: true },
          'payment_amount_mismatch' => { audiences: %i[operator], critical: true },
          'payment_claimed' => { audiences: %i[seller] },
          'payment_confirmed' => { audiences: %i[buyer] },
          'payment_self_confirmed' => { audiences: %i[seller], critical: true },
          'payment_rejected' => { audiences: %i[buyer] },
          'payment_place_gone' => { audiences: %i[buyer seller] },
          'cheque_received' => { audiences: %i[buyer] },
          'cheque_cleared' => { audiences: %i[buyer] },
          'cheque_bounced' => { audiences: %i[buyer seller], critical: true },
          'confirmation_reminder' => { audiences: %i[seller] },
          'hold_expiring' => { audiences: %i[buyer], critical: true },
          'subscription_renewing' => { audiences: %i[buyer] },
          'subscription_canceled' => { audiences: %i[buyer seller] },
          'subscription_past_due' => { audiences: %i[buyer], critical: true },
          'trial_ending' => { audiences: %i[buyer] },
          'trial_ended' => { audiences: %i[buyer] },
          'dispute_opened' => { audiences: %i[seller], critical: true },
          'dispute_resolved' => { audiences: %i[seller] },
          'settings_changed' => { audiences: %i[operator], critical: true },
          'event_dead_lettered' => { audiences: %i[operator], critical: true },
          'plan_sync_failed' => { audiences: %i[operator], critical: true },
          'credit_granted' => { audiences: %i[holder] },
          'renewal_invoice_issued' => { audiences: %i[buyer] },
          'renewal_reminder' => { audiences: %i[buyer] },
          'season_ending' => { audiences: %i[buyer] },
          'renewal_overdue' => { audiences: %i[buyer seller], critical: true },
          'grace_ending' => { audiences: %i[buyer], critical: true },
          'agreement_reacceptance_needed' => { audiences: %i[buyer], critical: true },
          'renewal_credit_insufficient' => { audiences: %i[buyer] },
          'entitlement_granted' => { audiences: %i[buyer] },
          'entitlement_lapsed' => { audiences: %i[buyer] }
        }.freeze

        def self.kind?(kind) = KINDS.key?(kind.to_s)

        def self.audiences(kind) = KINDS.fetch(kind.to_s).fetch(:audiences)

        def self.critical?(kind) = KINDS.fetch(kind.to_s, {}).fetch(:critical, false)
      end
    end
  end
end
