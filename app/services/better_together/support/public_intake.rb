# frozen_string_literal: true

module BetterTogether
  module Support
    # A request from the public form or from email. It waits, unseen by staff, for the emailed confirmation.
    # Past the caps nothing is saved or sent, and the sender is told the same thing as always.
    class PublicIntake
      PER_ADDRESS_PER_DAY = 3
      PER_PLATFORM_PER_HOUR = 50

      def initialize(request:, body:)
        @request = request
        @creator = BetterTogether::Support::RequestCreator.new(request:, body:)
      end

      def valid?
        request.valid?
      end

      def call
        creator.call unless capped?
      end

      private

      attr_reader :request, :creator

      def capped?
        recent = BetterTogether::SupportRequest.where(platform_id: request.platform_id, source: %w[public email])
        recent.where(guest_email: request.guest_email, created_at: 1.day.ago..).count >= PER_ADDRESS_PER_DAY ||
          recent.where(status: 'unconfirmed', created_at: 1.hour.ago..).count >= PER_PLATFORM_PER_HOUR
      end
    end
  end
end
