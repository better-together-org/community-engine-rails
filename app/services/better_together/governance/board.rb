# frozen_string_literal: true

module BetterTogether
  module Governance
    # What the Board tab shows one viewer: the terms they may read, and the offices nobody holds.
    class Board
      # A body seats many directors, so an empty director seat is not a vacancy.
      SEAT_ROLES = %w[governing_body_director].freeze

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

      private

      def visible
        @mandates ||= BetterTogether::GovernanceMandatePolicy::Scope.new(user, BetterTogether::GovernanceMandate).resolve

        BetterTogether::Governance::Roster.holdings(body).recorded.where(id: @mandates.select(:membership_id))
      end
    end
  end
end
