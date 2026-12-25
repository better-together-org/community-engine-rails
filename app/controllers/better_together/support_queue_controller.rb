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
      @support_requests = filtered(queue).includes(:requester, :assignee).order(updated_at: :desc).page(params[:page])
    end

    def show
      authorize @support_request, :private_record?
      @support_request.events.create!(action: 'viewed', actor: helpers.current_person)
      @messages = policy_scope(BetterTogether::SupportMessage)
                  .where(support_request_id: @support_request.id)
                  .includes(:author).with_attached_files.order(:created_at)
      @assignees = assignable
    end

    def claim
      authorize @support_request, :update?
      assign(helpers.current_person)
      redirect_to support_queue_item_path(@support_request), notice: t('better_together.support.notices.claimed')
    end

    def update
      authorize @support_request, :update?
      change_assignee if params[:support_request].key?(:assignee_id)
      change_status if STAFF_STATUSES.include?(params[:support_request][:status])
      redirect_to support_queue_item_path(@support_request), notice: t('better_together.support.notices.updated')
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

    def change_assignee
      id = params[:support_request][:assignee_id]
      return assign(nil) if id.blank?

      person = assignable.find { |holder| holder.id == id }
      assign(person) if person
    end

    def assign(person)
      return if @support_request.assignee_id == person&.id

      BetterTogether::SupportRequest.transaction do
        @support_request.update!(assignee: person)
        @support_request.events.create!(action: 'assigned', actor: helpers.current_person)
      end
    end

    def change_status
      status = params[:support_request][:status]
      return if status == @support_request.status

      BetterTogether::Support::StatusChange.call(request: @support_request, status:, actor: helpers.current_person)
    end
  end
end
