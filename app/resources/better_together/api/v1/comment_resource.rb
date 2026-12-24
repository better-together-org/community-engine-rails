# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # Replies. Read and write follow CommentPolicy, as on the site.
      class CommentResource < ::BetterTogether::Api::ApplicationResource
        model_name '::BetterTogether::Comment'

        attributes :content, :commentable_type, :commentable_id

        has_one :creator, class_name: 'Person'

        filters :commentable_type, :commentable_id

        before_save :set_creator
        after_save :announce_new_reply

        # A type that does not take replies is stored as nothing, which the policy refuses.
        def commentable_type=(value)
          allowed = BetterTogether::Commentable.included_in_models.map(&:name)
          _model.commentable_type = (value if allowed.include?(value))
        end

        def self.creatable_fields(_context)
          %i[content commentable_type commentable_id]
        end

        def self.updatable_fields(_context)
          []
        end

        private

        def set_creator
          return unless _model.new_record?

          _model.creator = context[:current_person]
          @new_reply = true
        end

        def announce_new_reply
          BetterTogether::ReplyCreator.announce(_model) if @new_reply
        end
      end
    end
  end
end
