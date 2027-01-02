# frozen_string_literal: true

module BetterTogether
  module Support
    # Adds a reply or note to a thread. A reply from the person who asked brings a resolved or
    # waiting request back to open.
    class ReplyCreator
      REOPENED_BY_REQUESTER = %w[resolved waiting_on_requester].freeze

      attr_reader :message

      def initialize(message:)
        @message = message
        @request = message.support_request
      end

      def call
        return false unless save

        # Reply by email saves inside a transaction; nothing may be sent before it commits.
        if message.kind_reply?
          ActiveRecord.after_all_transactions_commit { BetterTogether::Support::Notifications.new(request).replied(message) }
        end
        true
      end

      private

      attr_reader :request

      def save
        BetterTogether::SupportMessage.transaction do
          next false unless message.save

          reopen if from_requester? && REOPENED_BY_REQUESTER.include?(request.status)
          true
        end
      end

      def from_requester?
        message.kind_reply? && message.author_id == request.requester_id
      end

      def reopen
        request.update!(status: 'open', resolved_at: nil)
        request.events.create!(action: 'status_changed', actor: message.author)
      end
    end
  end
end
