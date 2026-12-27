# frozen_string_literal: true

module BetterTogether
  # Support staff asking the operator about a request addressed to them.
  class SupportEscalationsController < ApplicationController
    before_action :authenticate_user!
    before_action :disallow_robots
    before_action :set_parent
    after_action :verify_authorized

    def new
      load_form
    end

    def create
      escalation = BetterTogether::Support::Escalation.new(
        parent: @support_request, actor: helpers.current_person, **escalation_params
      )
      return render_again(escalation) unless escalation.call

      redirect_to support_request_path(escalation.request), notice: t('better_together.support.notices.escalated')
    end

    private

    # Only a request this person handles; anything else is missing to them.
    def set_parent
      @support_request = policy_scope(BetterTogether::SupportRequest,
                                      policy_scope_class: BetterTogether::SupportRequestPolicy::Queue).find(params[:id])
      authorize @support_request, :escalate?
    end

    def load_form
      @operator = BetterTogether::Support::RecipientResolver.operator_for(@support_request.platform)
      @messages = @support_request.messages.kind_reply.includes(author: :string_translations).order(:created_at)
    end

    def render_again(escalation)
      @subject = escalation.request.subject
      @note = params.dig(:escalation, :note)
      @ticked = Array(params.dig(:escalation, :message_ids))
      load_form
      flash.now[:alert] = reason_for(escalation)
      render :new, status: :unprocessable_entity
    end

    def reason_for(escalation)
      escalation.request.errors.full_messages.to_sentence.presence ||
        t('better_together.support_escalations.create.incomplete')
    end

    def escalation_params
      permitted = params.require(:escalation).permit(:subject, :note, message_ids: [])
      { subject: permitted[:subject], note: permitted[:note], message_ids: permitted[:message_ids] }
    end
  end
end
