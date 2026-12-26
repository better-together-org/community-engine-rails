# frozen_string_literal: true

module BetterTogether
  module Content
    # A picture with a heading, text and one link. Neighbouring cards are shown as a two column grid.
    # The picture sits above the text, or beside it when `placement` is start or end.
    class CardBlock < Image
      translates :heading, :link_label, type: :string
      translates :body_text, type: :text

      validates :heading, presence: true

      def inline_classes
        ['', container_class.presence, css_classes.presence].compact.join(' ')
      end

      def picker_label
        heading.presence || super
      end
    end
  end
end
