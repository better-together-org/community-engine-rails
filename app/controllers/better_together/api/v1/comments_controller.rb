# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # JSONAPI replies: list, read, create, edit and remove.
      class CommentsController < BetterTogether::Api::ApplicationController
        include BetterTogether::PerUserThrottling

        require_oauth_scopes :read_posts, :read, only: %i[index show]
        require_oauth_scopes :write_posts, :write, only: %i[create update destroy]

        throttle_per_user :comment_create, only: %i[create update]

        # The reply form refuses robots, so automated agent credentials cannot reply either.
        before_action :refuse_agent_replies, only: %i[create update]

        private

        # CommentResource narrows its records by what is being asked for.
        def context
          super.merge(params:)
        end

        def refuse_agent_replies
          render_agent_forbidden if agent_credential?
        end
      end
    end
  end
end
