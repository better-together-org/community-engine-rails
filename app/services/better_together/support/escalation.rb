# frozen_string_literal: true

module BetterTogether
  module Support
    # Asks the operator about a member's request. The operator gets a new, linked request holding
    # only what the steward wrote and the replies they ticked, never the thread or its notes.
    class Escalation
      attr_reader :request

      def initialize(parent:, actor:, subject:, note:, message_ids: [])
        @parent = parent
        @actor = actor
        @request = BetterTogether::SupportRequest.new(platform: parent.platform, requester: actor, parent:,
                                                      category: parent.category, subject:)
        @note = note.to_s.strip
        @copied = parent.messages.kind_reply.where(id: Array(message_ids)).order(:created_at).to_a
      end

      def call
        return false if note.blank? || !creator.call

        parent.events.create!(action: 'escalated', actor:)
        BetterTogether::Support::EscalationNotice.new(parent).escalated
        true
      end

      private

      attr_reader :parent, :actor, :note, :copied

      def creator
        BetterTogether::Support::RequestCreator.new(request:, body:)
      end

      # Copied text is quoted and unnamed: the steward types a name if the operator needs one.
      def body
        quotes = copied.map { |message| message.body.to_s.lines.map { |line| "> #{line.chomp}" }.join("\n") }
        [note, *quotes].join("\n\n")
      end
    end
  end
end
