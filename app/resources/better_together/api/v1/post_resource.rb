# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # Serializes the Post class for JSONAPI
      class PostResource < ::BetterTogether::Api::ApplicationResource
        model_name '::BetterTogether::Post'

        # Translated attributes
        attributes :title, :content

        # Standard attributes
        attributes :slug, :identifier, :privacy,
                   :published_at

        # Read only: moderation state, and reply figures that count only what the caller may read
        attributes :pinned_at, :locked_at, :reply_count, :last_activity_at

        # Categories by identifier (unknown identifiers are rejected)
        attribute :category_identifiers

        # Write-only: ids of existing blocks attached at the top of the body (never returned)
        attribute :attachment_block_ids

        # Write-only: a base64 cover image, and the id of an existing block featured at the top of a new post
        attributes :cover_image_data, :cover_image_filename, :video_block_id

        # Virtual attributes for attachments
        attribute :cover_image_url

        # Relationships
        has_one :creator, class_name: 'Person'

        # Filters
        filter :privacy
        filter :creator_id

        # The reply figures are worked out per caller, so they are not columns to sort by.
        def self.sortable_fields(context)
          super - %i[reply_count last_activity_at]
        end

        # Custom attribute methods
        def cover_image_url
          attachment_url(:cover_image)
        end

        def reply_count
          topic_summary.replies
        end

        def last_activity_at
          topic_summary.last_activity_at
        end

        # A backfill or import sends created_at on create to keep the original date, and updated_at on create or update
        # to set it back (saving blocks and the cover touches the record, see Post#apply_pinned_updated_at).
        def created_at=(value)
          _model.created_at = value
          _model.updated_at = value
          _model.pin_timestamps_to_creation = true
        end

        def updated_at=(value)
          _model.updated_at = value
          _model.pinned_updated_at = value
        end

        def fetchable_fields
          super - %i[attachment_block_ids cover_image_data cover_image_filename video_block_id]
        end

        # Creatable and updatable fields. created_at is create-only: it is never rewritten afterwards.
        def self.creatable_fields(context)
          read_only = %i[slug cover_image_url published_at pinned_at locked_at reply_count last_activity_at]

          super - read_only + %i[category_identifiers attachment_block_ids cover_image_data cover_image_filename
                                 video_block_id created_at updated_at]
        end

        def self.updatable_fields(context)
          creatable_fields(context) - %i[created_at video_block_id]
        end

        private

        def topic_summary
          # One listing per request, so the viewer's memberships are read once rather than per post.
          context[:topic_listing] ||= BetterTogether::TopicListing.new(user: context[:current_user])
          @topic_summary ||= context[:topic_listing].summaries([_model], posters: false).fetch(_model.id)
        end
      end
    end
  end
end
