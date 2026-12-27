# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # The thread of one request, and its history for the staff who answer it.
      class SupportMessagesController < BetterTogether::Api::ApplicationController
        include BetterTogether::Api::SupportRequestAccess
        include BetterTogether::PerUserThrottling

        require_oauth_scopes :read, only: %i[index events]
        require_oauth_scopes :write, only: :create
        throttle_per_user :support_message_create, only: :create

        before_action :set_request

        def index
          record_staff_view(@request)
          render_records(visible(BetterTogether::SupportMessage)
                         .where(support_request_id: @request.id).order(:created_at))
        end

        def create
          message = build_message
          authorize message, :create?
          @policy_used = true
          return render_record(message, status: :created) if BetterTogether::Support::ReplyCreator.new(message:).call

          render_invalid(message.errors)
        end

        def events
          authorize @request, :private_record?
          render_records(visible(BetterTogether::SupportEvent)
                         .where(support_request_id: @request.id).order(:created_at))
        end

        private

        def set_request
          @request = support_request(params[:support_request_id])
        end

        def build_message
          kind = new_attributes[:kind] == 'internal_note' ? 'internal_note' : 'reply'
          @request.messages.new(body: new_attributes[:body], kind:, author: current_user.person)
        end

        def resource_object(record)
          return event_object(record) if record.is_a?(BetterTogether::SupportEvent)

          { id: record.id, type: 'support_messages',
            attributes: record.slice(:support_request_id, :kind, :body, :author_id, :created_at) }
        end

        def event_object(event)
          { id: event.id, type: 'support_events', attributes: event.slice(:action, :actor_id, :created_at) }
        end
      end
    end
  end
end
