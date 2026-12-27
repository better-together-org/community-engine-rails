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

      # Saving and announcing are public for a caller that saves inside its own transaction and
      # must not send anything until that has committed.
      def save
        BetterTogether::SupportRequest.transaction do
          next false unless request.save

          request.events.create!(action: 'created', actor: request.requester)
          true
        end
      end

      def announce
        return BetterTogether::Support::Notifications.new(request).request_opened unless request.status_unconfirmed?

        BetterTogether::SupportMailer.with(support_request: request).confirmation.deliver_later
      end
    end
  end
end
