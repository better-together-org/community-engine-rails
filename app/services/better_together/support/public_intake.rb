# frozen_string_literal: true

module BetterTogether
  module Support
    # A request from the public form or from email. It waits, unseen by staff, for the emailed
    # confirmation. Past the cap for one address nothing is saved, and the answer does not change.
    # Past the cap for the whole platform the form says to come back; mail is left unanswered.
    class PublicIntake
      PER_ADDRESS_PER_DAY = 3
      PER_PLATFORM_PER_HOUR = 200

      def initialize(request:, body:)
        @request = request
        @creator = BetterTogether::Support::RequestCreator.new(request:, body:)
      end

      def valid?
        request.valid?
      end

      # :busy when the platform takes no more for now; otherwise :accepted.
      def call
        return :busy if platform_full?

        creator.call unless address_capped?
        :accepted
      end

      private

      attr_reader :request, :creator

      def recent
        BetterTogether::SupportRequest.where(platform_id: request.platform_id, source: %w[public email])
      end

      def address_capped?
        recent.where(guest_email: request.guest_email, created_at: 1.day.ago..).count >= PER_ADDRESS_PER_DAY
      end

      def platform_full?
        # Counted by source, so a flood of mail cannot close the form.
        full = recent.where(source: request.source, status: 'unconfirmed', created_at: 1.hour.ago..).count >= PER_PLATFORM_PER_HOUR
        Rails.logger.warn("support: public request cap reached on platform #{request.platform_id}") if full
        full
      end
    end
  end
end
