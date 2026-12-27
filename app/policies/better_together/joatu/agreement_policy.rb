# frozen_string_literal: true

module BetterTogether
  module Joatu
    # Authorization for Joatu agreements
    class AgreementPolicy < PlatformRecordPolicy
      def index? = user.present?

      def show?
        return false unless user.present?

        return can_view_connection_agreement? if connection_request_agreement?

        scope_allows_record?
      end

      def create?
        return false unless user.present?

        return can_manage_network_connections? if connection_request_agreement?

        sides_visible? && (participant? || can_manage_joatu?)
      end

      def update?
        return false unless user.present?

        return can_approve_network_connections? if connection_request_agreement?

        participant? || can_manage_joatu?
      end
      alias accept? update?
      alias reject? update?

      def cancel?
        return false unless user.present?
        return false unless record.status_accepted?

        return can_approve_network_connections? if connection_request_agreement?

        participant? || can_manage_joatu?
      end

      def fulfill?
        return false unless user.present?
        return false unless record.status_accepted?
        return false if connection_request_agreement?

        participant? || can_manage_joatu?
      end

      def destroy?
        return false unless user.present?

        return can_manage_network_connections? if connection_request_agreement?

        participant? || can_manage_joatu?
      end

      def participant?
        return false unless record.present?

        record.participant_for?(agent)
      end

      class Scope < PlatformRecordPolicy::Scope # rubocop:todo Style/Documentation
        def resolve # rubocop:todo Metrics/AbcSize
          return scope.none unless user.present?
          return platform_scoped if can_manage_joatu?
          return platform_scoped if can_manage_network_connections? && connection_request_agreement_scope?

          public_records = platform_scoped.where(privacy: 'public').within_privacy_ceiling

          # Agreements where the agent is either the offer or request creator
          offers = BetterTogether::Joatu::Offer.arel_table
          requests = BetterTogether::Joatu::Request.arel_table

          join = platform_scoped.joins(:offer, :request)
          participant_records = join.where(
            offers[:creator_id].eq(agent&.id).or(requests[:creator_id].eq(agent&.id))
          )

          public_records.or(platform_scoped.where(id: participant_records.select(:id)))
        end

        private

        def can_manage_joatu?
          permitted_to?('manage_joatu')
        end

        def can_manage_network_connections?
          permitted_to?('manage_network_connections')
        end

        def connection_request_agreement_scope?
          scope.joins(:request).where(better_together_joatu_requests: { type: 'BetterTogether::Joatu::ConnectionRequest' })
          true
        rescue StandardError
          false
        end
      end

      private

      # Agreeing to an offer or request discloses it, so each one named must already be open to the person.
      def sides_visible?
        return true unless record.try(:new_record?)

        [record.try(:offer), record.try(:request)].compact.all? { |side| Pundit.policy!(user, side).show? }
      end

      def connection_request_agreement?
        record.request.is_a?(BetterTogether::Joatu::ConnectionRequest)
      end

      def can_manage_joatu?
        permitted_to?('manage_joatu')
      end

      def can_manage_network_connections?
        permitted_to?('manage_network_connections')
      end

      def can_approve_network_connections?
        permitted_to?('approve_network_connections')
      end

      def can_view_connection_agreement?
        can_manage_network_connections? || can_approve_network_connections? || participant?
      end

      def scope_allows_record?
        self.class::Scope.new(user, record.class).resolve.where(id: record.id).exists?
      end
    end
  end
end
