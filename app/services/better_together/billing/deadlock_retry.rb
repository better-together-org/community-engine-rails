# frozen_string_literal: true

module BetterTogether
  module Billing
    # Money paths lock an order, its payments and a credit account, always in that order: the order, then its
    # payments, then the credit account. A refund or a resolved refund locks the order before the payment, the same
    # as a cancel does. Postgres still aborts one transaction if two clash (credit accounts are shared across
    # orders), which rolls back whole; running it again is safe, so the paths that can clash wrap themselves here.
    module DeadlockRetry
      ATTEMPTS = 3

      def self.run
        attempts = 0
        begin
          yield
        rescue ActiveRecord::Deadlocked
          attempts += 1
          raise if attempts >= ATTEMPTS

          retry
        end
      end
    end
  end
end
