# frozen_string_literal: true

module BetterTogether
  # allows for communication between people
  class Message < PlatformRecord
    include Reportable
    include Monitorable
    include Holdable

    monitors :content
    include Broadcastable

    belongs_to :conversation, touch: true
    belongs_to :sender, class_name: 'BetterTogether::Person', inverse_of: :sent_messages

    has_rich_text :content, encrypted: true

    validates :content, presence: true

    # As broadcasts_async_to, except that a held message is never pushed to other participants.
    after_create_commit -> { broadcast_append_later_to conversation, target: 'conversation_messages' }, unless: :held?
    after_update_commit -> { broadcast_replace_later_to conversation }, unless: :held?
    after_update_commit -> { broadcast_remove_to conversation }, if: :held?
    after_destroy_commit -> { broadcast_remove_to conversation }

    scope :readable_by, ->(person) { without_held(all, except_author: person) }

    # For a hold decided after the message was shown.
    def withdraw_from_open_pages
      broadcast_remove_to conversation
    end

    # Attributes permitted for strong parameters
    def self.permitted_attributes
      # include id and _destroy for nested attributes handling
      %i[id content _destroy]
    end
  end
end
