# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # Requests for help: the caller's own, and those their support role answers or sent on.
      class SupportRequestsController < BetterTogether::Api::ApplicationController
        include BetterTogether::Api::SupportRequestAccess
        include BetterTogether::PerUserThrottling

        ATTRIBUTES = %i[subject category status source requester_id assignee_id created_at updated_at].freeze

        require_oauth_scopes :read, only: %i[index show]
        require_oauth_scopes :write, only: :create
        throttle_per_user :support_request_create, only: :create

        def index
          page = params[:page][:number] if params[:page].is_a?(ActionController::Parameters)
          render_records(visible(BetterTogether::SupportRequest).order(updated_at: :desc).page(page).per(25))
        end

        def show
          request = support_request(params[:id])
          record_staff_view(request)
          render_record(request)
        end

        def create
          request = build_request
          authorize_opening(request)
          creator = BetterTogether::Support::RequestCreator.new(request:, body: new_attributes[:body])
          return render_record(request, status: :created) if creator.call

          render_invalid(request.errors)
        end

        private

        def build_request
          BetterTogether::SupportRequest.new(new_attributes.permit(:subject, :category)
                                                           .merge(platform: Current.platform,
                                                                  requester: current_user.person))
        end

        def authorize_opening(request)
          authorize request, :create?
          @policy_used = true
          # A request belongs to the whole platform, outside what a community-bound credential covers.
          raise Pundit::NotAuthorizedError if Current.credential_community
        end

        def resource_object(request)
          { id: request.id, type: 'support_requests', attributes: request.slice(*ATTRIBUTES) }
        end
      end
    end
  end
end
