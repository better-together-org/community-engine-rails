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

        # There is no column behind `content` to sort by.
        def self.sortable_fields(context)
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

          message = @model
          recipients = message.conversation.participants.where.not(id: message.sender_id).to_a
          notifier = ::BetterTogether::NewMessageNotifier.with(record: message, conversation_id: message.conversation_id)

          # The request is one transaction; a worker must not pick the job up before it commits.
          ActiveRecord.after_all_transactions_commit { notifier.deliver_later(recipients) }
        end
      end
    end
  end
end
