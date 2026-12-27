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
        return false unless sendable? && save

        creator.announce
        BetterTogether::Support::EscalationNotice.new(parent).escalated
        true
      end

      private

      attr_reader :parent, :actor, :note, :copied

      def sendable?
        return false if note.blank?
        return true if body.length <= BetterTogether::SupportMessage::MAX_BODY

        refuse('escalation_too_long')
      end

      # The parent is locked so two people submitting at once send the operator one request.
      def save
        parent.with_lock do
          next refuse('escalation_under_way') if parent.escalations.where.not(status: %w[resolved closed]).exists?
          next false unless creator.save

          parent.events.create!(action: 'escalated', actor:)
          true
        end
      end

      def refuse(reason)
        request.errors.add(:base, I18n.t("better_together.support.notices.#{reason}"))
        nil
      end

      def creator
        @creator ||= BetterTogether::Support::RequestCreator.new(request:, body:)
      end

      # Copied text is quoted and unnamed: the steward types a name if the operator needs one.
      def body
        quotes = copied.map { |message| message.body.to_s.lines.map { |line| "> #{line.chomp}" }.join("\n") }
        [note, *quotes].join("\n\n")
      end
    end
  end
end
