# frozen_string_literal: true

module BetterTogether
  # Support staff's side of the requests addressed to the platform being served.
  class SupportQueueController < ApplicationController
    STAFF_STATUSES = %w[open in_progress waiting_on_requester resolved closed].freeze

    before_action :authenticate_user!
    before_action :disallow_robots
    before_action :set_support_request, only: %i[show claim update]
    after_action :verify_authorized

    def index
      authorize BetterTogether::SupportRequest, :queue?
      @filters = params.permit(:status, :category, :mine).to_h.symbolize_keys
      names = { requester: :string_translations, assignee: :string_translations }
      @support_requests = filtered(queue).includes(names).order(updated_at: :desc).page(params[:page])
    end

    # What this platform's staff have asked of its operator.
    def operator
      authorize BetterTogether::SupportRequest, :queue?
      @operator = BetterTogether::Support::RecipientResolver.operator_for(Current.platform)
      @support_requests = policy_scope(BetterTogether::SupportRequest)
                          .confirmed.where(platform_id: Current.platform.id)
                          .where.not(recipient_platform_id: Current.platform.id)
                          .order(updated_at: :desc).page(params[:page])
    end

    def show
      authorize @support_request, :private_record?
      @support_request.events.create!(action: 'viewed', actor: helpers.current_person)
      @messages = policy_scope(BetterTogether::SupportMessage)
                  .where(support_request_id: @support_request.id)
                  .includes(author: :string_translations).with_attached_files.order(:created_at)
      @assignees = assignable
      @escalations = policy_scope(BetterTogether::SupportRequest).where(parent_id: @support_request.id).order(:created_at)
    end

    def claim
      authorize @support_request, :update?
      assign(helpers.current_person)
      redirect_to support_queue_item_path(@support_request), notice: t('better_together.support.notices.claimed')
    end

    def update
      authorize @support_request, :update?
      return head :bad_request if params[:support_request].blank?

      refused = changed?(:assignee_id) && !reassigned?
      change_status if changed?(:status) && STAFF_STATUSES.include?(manage_params[:status])
      redirect_to support_queue_item_path(@support_request), update_message(refused)
    end

    private

    def queue
      policy_scope(BetterTogether::SupportRequest, policy_scope_class: BetterTogether::SupportRequestPolicy::Queue)
    end

    def filtered(scope)
      scope = scope.where(status: @filters[:status].presence || (STAFF_STATUSES - %w[resolved closed]))
      scope = scope.where(category: @filters[:category]) if @filters[:category].present?
      scope = scope.where(assignee_id: helpers.current_person.id) if @filters[:mine] == '1'
      scope
    end

    # Only what this person handles: anything else is missing to them.
    def set_support_request
      @support_request = queue.find(params[:id])
    end

    def assignable
      BetterTogether::Support::Notifications.new(@support_request).holders
    end

    def manage_params
      params.require(:support_request).permit(:status, :assignee_id, :seen_status, :seen_assignee_id)
    end

    # True when the person altered the field, not merely resubmitted what their page showed.
    def changed?(field)
      manage_params.key?(field) && manage_params[field] != manage_params[:"seen_#{field}"]
    end

    def update_message(refused)
      return { alert: t('better_together.support.notices.assignee_unavailable') } if refused

      { notice: t('better_together.support.notices.updated') }
    end

    # Applies the chosen assignee; false when that person can no longer be assigned.
    def reassigned?
      id = manage_params[:assignee_id]
      person = assignable.find { |holder| holder.id == id }
      return false if id.present? && !person

      assign(person)
      true
    end

    def assign(person)
      return if @support_request.assignee_id == person&.id

      BetterTogether::SupportRequest.transaction do
        @support_request.update!(assignee: person)
        @support_request.events.create!(action: 'assigned', actor: helpers.current_person)
      end
    end

    def change_status
      status = manage_params[:status]
      return if status == @support_request.status

      BetterTogether::Support::StatusChange.call(request: @support_request, status:, actor: helpers.current_person)
    end
  end
end
