# frozen_string_literal: true

module BetterTogether
  module Support
    # Removes requests nobody confirmed within a week. Staff never saw them.
    class PurgeUnconfirmedJob < ApplicationJob
      KEEP_FOR = 7.days

      queue_as :default

      def perform
        BetterTogether::SupportRequest.where(status: 'unconfirmed', created_at: ...KEEP_FOR.ago).find_each(&:destroy!)
      end
    end
  end
end
