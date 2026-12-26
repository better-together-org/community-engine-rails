# frozen_string_literal: true

module BetterTogether
  # Records and ends terms on a governing body, from its Board tab.
  class GovernanceMandatesController < ApplicationController
    before_action :set_body
    after_action :verify_authorized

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
      membership = @body.person_community_memberships.joins(:governance_mandate)
                        .find_by!(better_together_governance_mandates: { id: params[:id] })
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
      params.require(:governance_mandate).permit(:member_id, :role_id, :kind, :starts_on, :ends_on, :start_precision,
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
      ends_at = date(term_params[:ends_on])

      { starts_at: date(term_params[:starts_on]), ends_at:, status: ends_at&.past? ? 'ended' : 'active' }
    end

    def mandate_attributes
      term_params.slice(:kind, :listed, :start_precision, :end_precision, :end_reason)
                 .to_h.compact_blank.merge(platform_id: @body.platform_id)
    end

    def finish_term(membership)
      membership.assign_attributes(status: 'ended', ends_at: date(term_params[:ends_on]) || Time.current,
                                   ended_reason: term_params[:end_reason])
      membership.governance_mandate.assign_attributes(
        term_params.slice(:end_reason, :end_precision).to_h.compact_blank
      )
      membership.save
    end

    # Terms are calendar days: noon UTC reads as the same day everywhere, and today never lands in the future.
    def date(value)
      return if value.blank?

      day = Date.iso8601(value)
      noon = Time.utc(day.year, day.month, day.day, 12)
      day <= Time.current.utc.to_date ? [noon, Time.current].min : noon
    rescue Date::Error
      nil
    end

    def errors_of(membership)
      membership.errors.full_messages.to_sentence
    end
  end
end
