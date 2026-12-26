# frozen_string_literal: true

module BetterTogether
  module Content
    # A block that shows one governing body. Which body is stored by id; who may see it is decided at render.
    module GoverningBodyBlock
      extend ActiveSupport::Concern

      included do
        store_attributes :content_data do
          body_id String, default: ''
        end
      end

      class_methods do
        def seed_references
          { body: { to: :community, many: false } }
        end
      end

      # Named by seed packets; nil when the id points at nothing that is a governing body.
      def body
        platform_records(BetterTogether::GoverningBody).find_by(id: body_id) if body_id.present?
      end

      def body=(record)
        self.body_id = record&.id.to_s
      end
    end
  end
end
