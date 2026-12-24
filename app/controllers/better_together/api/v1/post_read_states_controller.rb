# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # JSON:API for a person's own read marks. Posting one marks that post read now.
      class PostReadStatesController < BetterTogether::Api::ApplicationController
        require_oauth_scopes :read, only: %i[index show]
        require_oauth_scopes :write, only: :create

        # What a person has read is recorded by them, not by an automated agent.
        before_action :refuse_agent_marks, only: :create

        rescue_from Pundit::NotAuthorizedError, ActiveRecord::RecordNotFound do
          render json: { errors: [{ status: '404', title: 'Record not found' }] }, status: :not_found
        end

        def create
          post = BetterTogether::Post.find(params.dig(:data, :attributes, :post_id))
          mark = BetterTogether::PostReadState.new(person: current_user.person, post:, platform: post.platform)
          authorize mark, :create?
          @policy_used = true
          BetterTogether::PostReadState.read!(current_user.person, post)
          render_mark(BetterTogether::PostReadState.find_by!(person: current_user.person, post:))
        end

        private

        def refuse_agent_marks
          render_agent_forbidden if agent_credential?
        end

        def render_mark(mark)
          attributes = { post_id: mark.post_id, last_read_at: mark.last_read_at.iso8601 }
          render json: { data: { id: mark.id, type: 'post_read_states', attributes: } }, status: :created
        end
      end
    end
  end
end
