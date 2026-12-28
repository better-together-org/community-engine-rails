# frozen_string_literal: true

module BetterTogether
  module Joatu
    # AgreementsController manages offer-request agreements
    class AgreementsController < JoatuController # rubocop:todo Metrics/ClassLength
      # POST /joatu/requests/:request_id/agreements
      def create # rubocop:todo Metrics/MethodLength
        resource_instance(resource_params)
        # Support both nested params (joatu_agreement[offer_id]/[request_id])
        # and top-level params (offer_id/request_id) from UI buttons. Set before
        # authorizing, so the policy judges the pair that will be saved.
        @resource.offer_id ||= params[:offer_id]
        @resource.request_id ||= params[:request_id]

        authorize_resource
        return if performed?

        respond_to do |format|
          if @resource.save
            respond_to_create_success(format)
          else
            respond_to_create_failure(format)
          end
        end
      end

      # rubocop:todo-next Metrics/MethodLength
      def respond_to_create_success(format) # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
        format.html do
          redirect_to url_for(@resource.becomes(resource_class)),
                      notice: t('better_together.joatu.agreements.create.success',
                                default: "#{resource_class.model_name.human} was successfully created.")
        end
        format.turbo_stream do
          flash.now[:notice] =
            t('better_together.joatu.agreements.create.success',
              default: "#{resource_class.model_name.human} was successfully created.")
          redirect_to url_for(@resource.becomes(resource_class))
        end
      end

      def respond_to_create_failure(format) # rubocop:todo Metrics/MethodLength
        format.turbo_stream do
          render status: :unprocessable_entity, turbo_stream: [
            turbo_stream.replace(helpers.dom_id(@resource, 'form'),
                                 partial: 'form',
                                 locals: { resource_name.to_sym => @resource }),
            turbo_stream.update('form_errors',
                                partial: 'layouts/better_together/errors',
                                locals: { object: @resource })
          ]
        end
        # There is no agreements#new template, so send the person back with the reason.
        format.html do
          redirect_back fallback_location: joatu_hub_path, alert: @resource.errors.full_messages.to_sentence
        end
      end

      # GET /joatu/agreements/:id
      def show
        mark_notifications_read_for_record_id(@joatu_agreement.id)
        super
      end

      # POST /joatu/agreements/:id/accept
      def accept
        @joatu_agreement = set_resource_instance
        authorize @joatu_agreement
        begin
          @joatu_agreement.accept!
          redirect_to joatu_agreement_path(@joatu_agreement),
                      notice: t('flash.joatu.agreement.accepted')
        rescue ActiveRecord::RecordInvalid => e
          redirect_to joatu_agreement_path(@joatu_agreement),
                      alert: e.record.errors.full_messages.to_sentence.presence || 'Unable to accept agreement'
        end
      end

      # POST /joatu/agreements/:id/reject
      def reject
        @joatu_agreement = set_resource_instance
        authorize @joatu_agreement
        @joatu_agreement.reject!
        redirect_to joatu_agreement_path(@joatu_agreement),
                    notice: t('flash.joatu.agreement.rejected')
      end

      # POST /joatu/agreements/:id/fulfill
      def fulfill
        @joatu_agreement = set_resource_instance
        authorize @joatu_agreement
        begin
          @joatu_agreement.fulfill!
          redirect_to joatu_agreement_path(@joatu_agreement),
                      notice: t('flash.joatu.agreement.fulfilled', default: 'Agreement fulfilled.')
        rescue ActiveRecord::RecordInvalid => e
          redirect_to joatu_agreement_path(@joatu_agreement),
                      alert: e.record.errors.full_messages.to_sentence.presence || 'Unable to fulfill agreement'
        end
      end

      # POST /joatu/agreements/:id/cancel
      def cancel
        @joatu_agreement = set_resource_instance
        authorize @joatu_agreement
        begin
          @joatu_agreement.cancel!
          redirect_to joatu_agreement_path(@joatu_agreement),
                      notice: t('flash.joatu.agreement.cancelled', default: 'Agreement cancelled.')
        rescue ActiveRecord::RecordInvalid => e
          redirect_to joatu_agreement_path(@joatu_agreement),
                      alert: e.record.errors.full_messages.to_sentence.presence || 'Unable to cancel agreement'
        end
      end

      private

      # The offer and request are chosen when the agreement is made, never changed afterwards.
      def resource_params
        action_name == 'update' ? super.except(:offer_id, :request_id) : super
      end

      def resource_class
        BetterTogether::Joatu::Agreement
      end
    end
  end
end
