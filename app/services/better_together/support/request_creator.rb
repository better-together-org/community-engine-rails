# frozen_string_literal: true

module BetterTogether
  module Support
    # Saves a new request with its first message and history entry, then tells support staff.
    class RequestCreator
      attr_reader :request, :message

      def initialize(request:, body:, files: nil)
        @request = request
        @message = request.messages.build(body:, author: request.requester, source: request.source)
        @message.files.attach(files) if files.present?
      end

      def call
        return false unless save

        announce
        true
      end

      private

      def announce
        return BetterTogether::Support::Notifications.new(request).request_opened unless request.status_unconfirmed?

        BetterTogether::SupportMailer.with(support_request: request).confirmation.deliver_later
      end

      def save
        BetterTogether::SupportRequest.transaction do
          next false unless request.save

          request.events.create!(action: 'created', actor: request.requester)
          true
        end
      end
    end
  end
end
