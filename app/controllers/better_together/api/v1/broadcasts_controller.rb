# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # JSON:API for broadcasts. Writes go through the same policy, picker and sender as the screens.
      class BroadcastsController < BetterTogether::Api::ApplicationController
        include BetterTogether::PerUserThrottling
        include BroadcastRendering

        require_oauth_scopes :admin, :read, only: %i[index show]
        require_oauth_scopes :admin, only: %i[create update deliver schedule cancel]

        # A message to many people is a person's to write and send, so agent credentials only read.
        before_action :refuse_agent_broadcasts, only: %i[create update deliver schedule cancel]
        throttle_per_user :broadcast_send, only: %i[deliver schedule]
        before_action :set_broadcast, only: %i[update deliver schedule cancel]

        # Hide what may not be seen or done, as the JSON:API actions do.
        rescue_from Pundit::NotAuthorizedError, ActiveRecord::RecordNotFound do
          render json: { errors: [{ status: '404', title: 'Record not found' }] }, status: :not_found
        end

        rescue_from BetterTogether::BroadcastSender::Refused do |refusal|
          render_errors([refusal.message])
        end

        def create
          @broadcast = build_broadcast
          authorize_broadcast(:create?)
          save(:created)
        end

        def update
          @broadcast.with_lock do
            authorize_broadcast(:update?)
            save(:ok)
          end
        end

        # POST /api/v1/broadcasts/:id/send with {"meta": {"confirm": true}}
        def deliver
          authorize_broadcast(:deliver?)
          return render_errors([refusal_text(:confirm)]) unless confirmed?

          sender.send_now
          render_broadcast(:accepted)
        end

        def schedule
          authorize_broadcast(:deliver?)
          return render_errors([refusal_text(:confirm)]) unless confirmed?

          sender.schedule(parsed_time(params.dig(:meta, :scheduled_at)))
          render_broadcast(:accepted)
        end

        def cancel
          authorize_broadcast(:cancel?)
          sender.cancel
          render_broadcast(:ok)
        end

        private

        def refuse_agent_broadcasts
          render_agent_forbidden if agent_credential?
        end

        def set_broadcast
          @broadcast = BetterTogether::CredentialCommunityBound.apply(
            BetterTogether::Broadcast.for_platform(current_platform)
          ).find(params[:id])
        end

        def authorize_broadcast(query)
          authorize @broadcast, query
          @policy_used = true
        end

        def build_broadcast
          community = attributes_param[:community_id].presence &&
                      policy_scope(BetterTogether::Community).find(attributes_param[:community_id])
          BetterTogether::Broadcast.new(platform: current_platform, community:, sender: current_user.person,
                                        kind: community ? 'community_announcement' : 'platform_update')
        end

        def current_platform
          BetterTogether::PlatformRecordPolicy.resolve_current_platform
        end

        def attributes_param
          params.fetch(:data, {}).fetch(:attributes, {})
                .permit(:subject, :body, :kind, :community_id)
        end

        def save(status)
          apply_audience
          @broadcast.assign_attributes(attributes_param.except(:community_id).to_h)
          return render_broadcast(status) if @broadcast.save

          render_errors(@broadcast.errors.full_messages)
        end

        # Taken unfiltered so the picker can refuse a malformed list instead of reading it as empty.
        def apply_audience
          attributes = params.dig(:data, :attributes)
          return unless attributes&.key?(:audience)

          audience = attributes[:audience]
          picker.apply(audience.respond_to?(:to_unsafe_h) ? audience.to_unsafe_h : audience)
        end

        def picker
          BetterTogether::BroadcastPicker.new(@broadcast, current_user)
        end

        def sender
          BetterTogether::BroadcastSender.new(@broadcast, by: current_user.person)
        end

        def confirmed?
          ActiveModel::Type::Boolean.new.cast(params.dig(:meta, :confirm)) == true
        end

        def parsed_time(value)
          value.present? && Time.iso8601(value.to_s)
        rescue ArgumentError
          nil
        end

        def refusal_text(reason)
          t("better_together.broadcasts.refused.#{reason}")
        end
      end
    end
  end
end
