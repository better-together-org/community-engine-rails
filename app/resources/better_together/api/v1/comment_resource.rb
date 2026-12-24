# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # Replies. Read and write follow CommentPolicy, as on the site.
      class CommentResource < ::BetterTogether::Api::ApplicationResource
        model_name '::BetterTogether::Comment'

        attributes :content, :commentable_type, :commentable_id, :reply_to_id, :edited_at, :removed_at, :hidden_at

        has_one :creator, class_name: 'Person'

        filters :commentable_type, :commentable_id

        before_save :set_creator, :drop_formatting
        after_save :announce_new_reply

        # A type that does not take replies is stored as nothing, which the policy refuses.
        def commentable_type=(value)
          allowed = BetterTogether::Commentable.included_in_models.map(&:name)
          _model.commentable_type = (value if allowed.include?(value))
        end

        def self.creatable_fields(_context)
          %i[content commentable_type commentable_id reply_to_id]
        end

        def self.updatable_fields(_context)
          %i[content]
        end

        # Removing a reply clears its words and leaves the placeholder, as on the site.
        def _remove
          _model.remove!
          :completed
        end

        # The visibility scope checks each commented record, so it only ever runs over one reply or one
        # commentable: a list needs filter[commentable_id]. Removal skips it, as on the site, so that
        # CommentPolicy#destroy? alone decides what a moderator may remove.
        def self.records(options = {})
          context = options[:context]
          params = context[:params]
          replies = _model_class.where(narrowing(params))
          return replies.where(platform_id: Current.platform&.id) if params[:action] == 'destroy'

          context[:policy_used]&.call
          # The scope preloads creators for the site's list; here that join would repeat every row.
          Pundit.policy_scope!(context[:current_user], replies).except(:includes)
        end

        def self.narrowing(params)
          return { id: params[:id] } if params[:id]

          # A create is answered from the discussion it wrote to; it sends no filter.
          wanted = params[:action] == 'create' ? params.dig(:data, :attributes) : params[:filter]
          { commentable_id: (wanted && wanted[:commentable_id]).to_s.split(',').first(1) }
        end
        private_class_method :narrowing

        private

        # The API writes plain words; keeping old formatting would show something else on the site.
        def drop_formatting
          _model.rich_content = nil if !_model.new_record? && _model.content_changed? && _model.rich_content.present?
        end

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
