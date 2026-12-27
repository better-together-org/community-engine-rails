# frozen_string_literal: true

module BetterTogether
  module Support
    # A reply by email joins the thread only where the reply form would have accepted it.
    # The token was already matched to the sender's address.
    class EmailReply
      def initialize(token:, mail:)
        @token = token
        @request = token.repliable
        @mail = mail
      end

      def call(body)
        return if InboundText.automatic?(mail) || !open_thread?

        message = request.messages.new(body: InboundText.message_body(body, mail, reply: true), source: 'email', author: token.recipient)
        return unless allowed?(message) && BetterTogether::Support::ReplyCreator.new(message:).call

        token.extend_lifetime!
        message
      end

      private

      attr_reader :token, :request, :mail

      def open_thread?
        !request.status_closed? && !request.status_unconfirmed?
      end

      def allowed?(message)
        return request.from_guest? && token.guest_email.casecmp?(request.guest_email) unless token.recipient

        user = token.recipient.user
        user.present? && BetterTogether::SupportMessagePolicy.new(user, message).create?
      end
    end
  end
end
