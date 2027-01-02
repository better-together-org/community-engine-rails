# frozen_string_literal: true

module BetterTogether
  # Access control for calendars
  class EventPolicy < PlatformRecordPolicy
    prepend BetterTogether::HeldContentPolicy

    include SelfServicePublishablePolicy
    include EventHostAuthorizable

    def index?
      true
    end

    def show?
      return false if blocked_with_creator?

      (public_or_member_scoped_community?(record) && record.starts_at.present?) ||
        creator_or_platform_steward ||
        event_host_member? ||
        invitation? ||
        valid_invitation_token?
    end

    def ics?
      record.starts_at.present? && show?
    end

    def new?
      create?
    end

    def update?
      creator_or_platform_steward || event_host_member? || community_event_manager?
    end

    def create?
      return false unless user.present?

      platform_manager? || community_event_manager? || self_service_event_creator?
    end

    def available_hosts?
      # Users who can create or edit events can view available hosts
      user.present? && (platform_manager? || agent&.valid_event_host_ids&.any?)
    end

    def recurrence_preview?
      # Same eligibility as viewing available hosts: anyone who could
      # plausibly create/edit an event can preview a recurrence rule
      # while filling out the form.
      available_hosts?
    end

    def destroy?
      creator_or_platform_steward || event_host_member? || community_event_manager?
    end

    # RSVP policy methods
    def rsvp_interested?
      show? && user.present?
    end

    def rsvp_going?
      show? && user.present?
    end

    def rsvp_cancel?
      show? && user.present?
    end

    # event_host_member?/community_event_manager? are provided by the
    # EventHostAuthorizable concern (shared with EventOccurrencePolicy).

    # Self-serve event creation: any person who could represent one of the
    # submitted event_hosts (via community membership), gated by having
    # accepted the content publishing agreement. Deliberately bespoke rather
    # than the shared module's #self_service_content_creator?, since Event
    # has no direct :community association and event_host_member? already
    # correctly resolves host-standing against the submitted event_hosts.
    def self_service_event_creator?
      event_host_member? && accepted_content_publishing_agreement?
    end

    # Filtering and sorting for calendars according to permissions and context
    class Scope < PlatformRecordPolicy::Scope
      prepend BetterTogether::HeldContentScope

      include PlatformEditorialContent

      def resolve
        platform_scoped.with_attached_cover_image
                       .includes(:string_translations, :location, :event_hosts, categorizations: {
                                   category: %i[
                                     string_translations cover_image_attachment cover_image_blob
                                   ]
                                 }).order(
                                   starts_at: :asc, created_at: :desc
                                 ).where(permitted_query)
      end

      # Public (not protected) so EventResource (JSON:API) can build an
      # EventPolicy::Scope instance and reuse this exact privacy/status/
      # connection predicate, instead of hand-duplicating it. #resolve above
      # isn't reusable as-is for that purpose: its .includes(categorizations:
      # { category: ... }) is a polymorphic association ActiveRecord cannot
      # eagerly load via includes(), which is why EventResource needs the
      # predicate alone, applied to its own relation.
      # rubocop:todo-next Metrics/MethodLength
      def permitted_query # rubocop:todo Metrics/AbcSize, Metrics/MethodLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
        events_table = ::BetterTogether::Event.arel_table
        event_hosts_table = ::BetterTogether::EventHost.arel_table

        query = visible_privacy_query(events_table)

        # Draft events are only visible to people connected to them (creator, hosts,
        # attendees, invitees). Platform managers also see the platform's own events
        # (private and draft included), never events hosted by people or other communities.
        query = query.and(events_table[:status].not_eq('draft'))

        if agent
          query = query.or(
            events_table[:creator_id].eq(agent.id)
          )

          if agent.valid_event_host_ids.any?
            event_ids = event_hosts_table
                        .where(event_hosts_table[:host_id].in(agent.valid_event_host_ids))
                        .project(:event_id)
            query = query.or(
              events_table[:id].in(event_ids)
            )
          end

          if agent.event_attendances.any?
            event_ids = agent.event_attendances.pluck(:event_id)
            query = query.or(
              events_table[:id].in(event_ids)
            )
          end

          if agent.event_invitations.any?
            event_ids = agent.event_invitations.pluck(:invitable_id)
            query = query.or(
              events_table[:id].in(event_ids)
            )
          end
        else
          # Events must have a start time to be shown to people who aren't connected to the event
          query = query.and(events_table[:starts_at].not_eq(nil))
        end

        query = query.or(platform_editorial_events(events_table)) if platform_event_manager?

        # Add logic for invitation token access
        if invitation_token.present?
          invitation_table = ::BetterTogether::EventInvitation.arel_table
          event_ids_with_valid_invitations = invitation_table
                                             .where(invitation_table[:token].eq(invitation_token))
                                             .where(invitation_table[:status].eq('pending'))
                                             .project(:invitable_id)

          query = query.or(events_table[:id].in(event_ids_with_valid_invitations))
        end

        query.and(excluding_block_related_creators(events_table))
      end

      private

      # Hides events created by people who blocked, or are blocked by, the viewer.
      def excluding_block_related_creators(events_table)
        blocked_ids = agent&.block_related_person_ids
        return events_table[:id].eq(events_table[:id]) if blocked_ids.blank?

        events_table[:creator_id].eq(nil).or(events_table[:creator_id].not_in(blocked_ids))
      end

      def platform_editorial_events(events_table)
        event_hosts_table = ::BetterTogether::EventHost.arel_table
        community_hosted_ids = event_hosts_table.project(:event_id).where(
          event_hosts_table[:host_type].eq('BetterTogether::Community')
            .and(event_hosts_table[:host_id].in(platform_editorial_community_ids))
        )
        events_table[:id].in(community_hosted_ids).or(events_table[:privacy].not_eq('private'))
      end

      def platform_event_manager?
        permitted_to?('manage_platform_settings', current_platform) || permitted_to?('manage_platform', current_platform)
      end
    end

    # creator_or_platform_steward is provided by the EventHostAuthorizable concern.

    def blocked_with_creator?
      agent.present? && agent.block_between?(record.try(:creator))
    end

    def invitation?
      return false unless agent.present?

      # Check if the current person has an invitation to this event
      BetterTogether::EventInvitation.exists?(
        invitable: record,
        invitee: agent
      )
    end

    # Check if there's a valid invitation token for this event
    def valid_invitation_token?
      return false unless invitation_token.present?

      invitation = BetterTogether::EventInvitation.find_by(
        token: invitation_token,
        invitable: record
      )

      invitation.present? && invitation.status_pending?
    end
  end
end
