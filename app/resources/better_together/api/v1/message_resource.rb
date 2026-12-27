# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # Serializes the Message class for JSONAPI
      # Message content is encrypted at rest via has_rich_text :content, encrypted: true
      class MessageResource < ::BetterTogether::Api::ApplicationResource
        model_name '::BetterTogether::Message'

        # Standard attributes. `content` is accepted when sending and read back as `content_plain_text`.
        attribute :content
        attribute :content_plain_text

        # Relationships
        has_one :sender, class_name: 'Person'
        has_one :conversation

        def content=(value)
          @model.content = value.to_s
        end

        def fetchable_fields
          super - %i[content]
        end

        # Custom attribute: return plain text of rich text content
        def content_plain_text
          @model.content&.to_plain_text
        end

        # Scope messages to conversations the current user participates in
        def self.records(options = {})
          context = options[:context]
          person = context&.dig(:current_person)

          if person
            conversation_ids = ::BetterTogether::ConversationParticipant
                               .where(person_id: person.id)
                               .select(:conversation_id)
            super.where(conversation_id: conversation_ids)
          else
            super.none
          end
        end

        # The sender is whoever is signed in, never a client's choice.
        before_save { @model.sender = context[:current_person] if @model.new_record? }

        # Tell the other participants, as the message form does.
        after_save :notify_participants

        # Creatable fields
        def self.creatable_fields(_context)
          %i[content conversation]
        end

        def self.updatable_fields(_context)
          [] # Messages are immutable once sent
        end

        private

        def notify_participants
          return unless @model.previously_new_record?

          recipients = @model.conversation.participants.where.not(id: @model.sender_id)
          ::BetterTogether::NewMessageNotifier.with(record: @model, conversation_id: @model.conversation_id)
                                              .deliver_later(recipients.to_a)
        end
      end
    end
  end
end
