# frozen_string_literal: true

module BetterTogether
  module Content
    # Renders a collection of BetterTogether::Event records
    class EventsBlock < Block
      include ::BetterTogether::Content::ResourceBlockAttributes

      EVENT_SCOPES = %w[upcoming recent all].freeze
      CARD_IMAGE_SHAPES = %w[landscape portrait].freeze
      CARD_TOGGLES = { show_hosts: 'true', show_privacy: 'true', show_location: 'true', show_summary: 'false' }.freeze

      store_attributes :content_data do
        event_scope String, default: 'upcoming'
        card_image_shape String, default: 'landscape'
        CARD_TOGGLES.each { |name, value| public_send(name, String, default: value) }
      end

      validates :event_scope, inclusion: { in: EVENT_SCOPES }
      validates :card_image_shape, inclusion: { in: CARD_IMAGE_SHAPES }

      # What each event card in this block shows.
      def card_options
        CARD_TOGGLES.keys.index_with { |name| public_send(name) == 'true' }.merge(image_shape: card_image_shape)
      end

      def self.extra_permitted_attributes
        super + %i[event_scope card_image_shape] + CARD_TOGGLES.keys
      end
    end
  end
end
