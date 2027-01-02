# frozen_string_literal: true

module BetterTogether
  # Records a governing body's meetings, from its Board tab.
  class GovernanceMeetingsController < ApplicationController
    LINKED = { event_id: 'BetterTogether::Event', agenda_page_id: 'BetterTogether::Page',
               minutes_page_id: 'BetterTogether::Page' }.freeze

    before_action :set_body
    after_action :verify_authorized

    def create
      meeting = @body.governance_meetings.new
      authorize meeting

      save(meeting, 'recorded', context: :recording)
    end

    def update
      meeting = find_meeting
      authorize meeting

      save(meeting, 'updated', context: :keeping)
    end

    def destroy
      meeting = find_meeting
      authorize meeting

      meeting.destroy!
      back(notice: t('better_together.governance.meetings.removed'))
    end

    private

    def set_body
      @body = BetterTogether::GoverningBody.friendly_find_in_platform(params[:community_id])
    end

    def find_meeting
      @body.governance_meetings.find(params[:id])
    end

    def save(meeting, outcome, context:)
      meeting.assign_attributes(meeting_attributes(meeting))
      return back(notice: t("better_together.governance.meetings.#{outcome}")) if meeting.save(context:)

      back(alert: meeting.errors.full_messages.to_sentence)
    end

    def back(flash)
      redirect_to community_path(@body, anchor: 'board'), **flash, status: :see_other
    end

    def submitted_attributes
      submitted = params[:governance_meeting]
      return {} unless submitted.is_a?(ActionController::Parameters)

      submitted.permit(*BetterTogether::GovernanceMeeting.extra_permitted_attributes)
    end

    # An event or page may be newly linked only by someone who can see it; a link already there is kept as it is.
    def meeting_attributes(meeting)
      attributes = submitted_attributes
      LINKED.each do |key, model|
        next if attributes[key].blank? || attributes[key] == meeting.public_send(key)

        attributes[key] = viewable(model.constantize, attributes[key]).id
      end
      attributes
    end

    def viewable(model, id)
      record = policy_scope(model).find(id)
      raise ActiveRecord::RecordNotFound unless policy(record).show?

      record
    end
  end
end
