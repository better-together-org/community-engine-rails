# frozen_string_literal: true

module BetterTogether
  # Records and ends terms on a governing body, from its Board tab.
  class GovernanceMandatesController < ApplicationController
    before_action :set_body
    after_action :verify_authorized
    rescue_from Date::Error, with: :refuse_date

    def create
      membership = build_term
      authorize membership.governance_mandate

      if membership.save
        redirect_to board_path, notice: t('better_together.governance.board.recorded'), status: :see_other
      else
        redirect_to board_path, alert: errors_of(membership), status: :see_other
      end
    end

    def finish
      membership = office_term
      authorize membership.governance_mandate, :update?

      if finish_term(membership)
        redirect_to board_path, notice: t('better_together.governance.board.ended'), status: :see_other
      else
        redirect_to board_path, alert: errors_of(membership), status: :see_other
      end
    end

    private

    def set_body
      @body = BetterTogether::GoverningBody.friendly_find_in_platform(params[:community_id])
    end

    def board_path
      community_path(@body, anchor: 'board')
    end

    def term_params
      params.fetch(:governance_mandate, {}).permit(:member_id, :role_id, :kind, :starts_on, :ends_on, :start_precision,
                                                   :end_precision, :end_reason, :listed)
    end

    def board
      BetterTogether::Governance::Board.new(@body, current_user)
    end

    # A term that is already over is history: it is recorded as ended and nobody is told about it.
    def build_term
      membership = @body.person_community_memberships.new(seat_attributes.merge(term_dates))
      membership.skip_notifications = membership.ended?
      membership.build_governance_mandate(mandate_attributes)
      membership
    end

    def seat_attributes
      { member: policy_scope(BetterTogether::Person).find(term_params[:member_id]),
        role: board.office_roles.find(term_params[:role_id]) }
    end

    def term_dates
      days = BetterTogether::Governance::TermDays.new(starts_on: term_params[:starts_on],
                                                      ends_on: term_params[:ends_on])

      { starts_at: days.starts_at, ends_at: days.ends_at, status: status_until(days.ends_at) }
    end

    # A term with an end date still to come is running until then.
    def status_until(ends_at)
      ends_at && !ends_at.future? ? 'ended' : 'active'
    end

    # Only terms in an office without permissions are ended here; anything else is managed with the members.
    def office_term
      @body.person_community_memberships.joins(:governance_mandate)
           .where(role_id: board.office_roles.map(&:id))
           .find_by!(better_together_governance_mandates: { id: params[:id] })
    end

    def mandate_attributes
      term_params.slice(:kind, :listed, :start_precision, :end_precision, :end_reason)
                 .to_h.compact_blank.merge(platform_id: @body.platform_id)
    end

    def finish_term(membership)
      ends_at = finish_time(membership)
      membership.assign_attributes(status: status_until(ends_at), ends_at:, ended_reason: term_params[:end_reason])
      membership.governance_mandate.assign_attributes(term_params.slice(:end_reason, :end_precision).to_h.compact_blank)
      membership.save
    end

    def finish_time(membership)
      days = BetterTogether::Governance::TermDays.new(ends_on: term_params[:ends_on], starts_at: membership.starts_at)

      days.ends_at || Time.current
    end

    def refuse_date
      skip_authorization
      redirect_to board_path, alert: t('better_together.governance.board.invalid_date'), status: :see_other
    end

    def errors_of(membership)
      membership.errors.full_messages.to_sentence
    end
  end
end
