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

      save(meeting, 'recorded')
    end

    def update
      meeting = find_meeting
      authorize meeting

      save(meeting, 'updated')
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

    def save(meeting, outcome)
      meeting.assign_attributes(meeting_attributes(meeting))
      return back(notice: t("better_together.governance.meetings.#{outcome}")) if meeting.save

      back(alert: meeting.errors.full_messages.to_sentence)
    end

    def back(flash)
      redirect_to community_path(@body, anchor: 'board'), **flash, status: :see_other
    end

    # An event or page may be newly linked only by someone who can see it; a link already there is kept as it is.
    def meeting_attributes(meeting)
      attributes = params.fetch(:governance_meeting, {})
                         .permit(*BetterTogether::GovernanceMeeting.extra_permitted_attributes)
      LINKED.each do |key, model|
        next if attributes[key].blank? || attributes[key] == meeting.public_send(key)

        attributes[key] = policy_scope(model.constantize).find(attributes[key]).id
      end
      attributes
    end
  end
end
