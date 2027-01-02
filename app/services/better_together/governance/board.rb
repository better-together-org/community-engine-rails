# frozen_string_literal: true

module BetterTogether
  module Governance
    # What the Board tab shows one viewer: the terms they may read, and the offices nobody holds.
    class Board
      # A body seats many directors, so an empty director seat is not a vacancy.
      SEAT_ROLES = %w[governing_body_director].freeze
      PAST_BOARD_LIMIT = 30

      attr_reader :body, :user

      def initialize(body, user)
        @body = body
        @user = user
      end

      # Terms running now or starting later.
      def current
        @current ||= visible.where(BetterTogether::PersonCommunityMembership.not_ended_by(Time.current)).to_a
      end

      def former
        @former ||= visible.former.reorder(ends_at: :desc).to_a
      end

      # The offices a term can be recorded in. They carry no permissions, so recording one grants nothing.
      def office_roles
        @office_roles ||= BetterTogether::Role.for_platform(body.platform)
                                              .where(resource_type: 'BetterTogether::GoverningBody')
                                              .where.not(identifier: BetterTogether::GoverningBody::RECORDS_KEEPER_ROLE)
                                              .where.missing(:role_resource_permissions)
                                              .includes(:string_translations, :text_translations).positioned
      end

      def vacancies
        held = BetterTogether::Governance::Roster.current(body).pluck(:role_id)

        office_roles.reject { |role| held.include?(role.id) || SEAT_ROLES.include?(role.identifier) }
      end

      # [date, terms] for the board as it stood after each past annual meeting, newest first. The meeting record
      # stays private: only its date is used, and only when this viewer can open the meeting's event.
      def past_boards
        @past_boards ||= annual_meeting_dates.filter_map do |date|
          # Term days are stored at noon UTC, so the viewer's zone must not move the end of the day.
          terms = visible.held_on(date.to_time(:utc).end_of_day).where.not(starts_at: nil).to_a

          [date, terms] if terms.any?
        end
      end

      private

      def annual_meeting_dates
        BetterTogether::GovernanceMeeting.where(body_id: body.id, kind: 'annual', held_on: ...Date.current)
                                         .where.not(event_id: nil).includes(:event).latest_first
                                         .limit(PAST_BOARD_LIMIT)
                                         .select { |meeting| dated_by_visible_event?(meeting) }
                                         .map(&:held_on)
      end

      # The date shown must be the one this viewer can already read on the published event.
      def dated_by_visible_event?(meeting)
        event = meeting.event

        !event.status_draft? && event.local_starts_at&.to_date == meeting.held_on &&
          Pundit.policy!(user, event).show?
      end

      def visible
        @mandates ||= BetterTogether::GovernanceMandatePolicy::Scope.new(user, BetterTogether::GovernanceMandate).resolve

        BetterTogether::Governance::Roster.holdings(body).recorded.where(id: @mandates.select(:membership_id))
      end
    end
  end
end
