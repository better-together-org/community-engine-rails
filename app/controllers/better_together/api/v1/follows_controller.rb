# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # JSON:API for a person's own follows. Writing sets the choice for a target, as the buttons do.
      class FollowsController < BetterTogether::Api::ApplicationController
        include BetterTogether::RetriesLostRace

        require_oauth_scopes :read, only: %i[index show]
        require_oauth_scopes :write, only: :create

        # What a person follows is theirs to choose, not an automated agent's.
        before_action :refuse_agent_follows, only: :create

        rescue_from Pundit::NotAuthorizedError, ActiveRecord::RecordNotFound do
          render json: { errors: [{ status: '404', title: 'Record not found' }] }, status: :not_found
        end

        def create
          retrying_lost_race { save_choice }
        end

        private

        def save_choice
          follow = BetterTogether::FollowChoice.new(current_user.person, attributes_param).record
          authorize follow, follow.new_record? ? :create? : :update?
          @policy_used = true
          status = follow.new_record? ? :created : :ok
          return render_follow(follow, status) if follow.save

          errors = follow.errors.full_messages.map { |detail| { status: '422', title: 'Unprocessable', detail: } }
          render json: { errors: }, status: :unprocessable_content
        end

        def refuse_agent_follows
          render_agent_forbidden if agent_credential?
        end

        def attributes_param
          params.fetch(:data, {}).fetch(:attributes, {})
                .permit(:followable_type, :followable_id, :community_id, :state)
        end

        def render_follow(follow, status)
          attributes = %w[state followable_type followable_id community_id]
                       .to_h { |name| [name, follow.public_send(name)] }
          render json: { data: { id: follow.id, type: 'follows', attributes: } }, status:
        end
      end
    end
  end
end
