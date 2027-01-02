# frozen_string_literal: true

module BetterTogether
  class PersonPolicy < PlatformRecordPolicy # rubocop:todo Style/Documentation
    include SelfServicePublishablePolicy

    def index?
      user.present?
    end

    def show?
      me? || can_read_private_people? || visible_in_scope?
    end

    # The ids among +people+ whose profile +user+ may open: #show? for a list, in one query.
    def self.visible_ids(user, people)
      ids = people.map(&:id).uniq
      return ids.to_set if new(user, BetterTogether::Person).send(:can_read_private_people?)

      scoped = self::Scope.new(user, BetterTogether::Person).resolve.where(id: ids)
      own = ids & [user&.person&.id]

      (scoped.except(:includes, :preload, :eager_load, :order).pluck(:id) + own).to_set
    end

    # Gate for the record's attached media (ActiveStorageSecurity#enforce_download_policy!): the same
    # audience as the record itself. Without this method the gate lets any signed-in user through.
    def download?
      show?
    end

    # Name and picture only. Wider than show?: people in a shared conversation see who they are
    # talking to without being able to open a profile they may not see.
    def show_identity?
      show? || conversation_partner?
    end

    def download_attachment?(name)
      name.to_s == 'profile_image' ? show_identity? : download?
    end

    def create?
      user.present? && permitted_to?('create_person', current_platform)
    end

    def new?
      create?
    end

    def update?
      user.present? && (me? || permitted_to?('update_person', record.platform) || edits_unclaimed_profile?)
    end

    # Member status is operated separately from profile content: managers suspend and restore
    # accounts without opening the profile.
    def suspend?
      user.present? && platform_manager? && !me?
    end

    def restore?
      suspend?
    end

    def edit?
      update?
    end

    def destroy?
      user.present? && permitted_to?('delete_person', record.platform)
    end

    def me?
      user.present? && record === user.person # rubocop:todo Style/CaseEquality
    end

    class Scope < PlatformRecordPolicy::Scope # rubocop:todo Style/Documentation
      def resolve # rubocop:todo Metrics/AbcSize, Metrics/MethodLength, Metrics/CyclomaticComplexity
        base_scope = scope.with_translations

        # Platform isolation: all people must belong to current platform
        return base_scope.none unless current_platform

        base_scope = platform_scoped(base_scope)

        # Explicit directory access sees every person on the platform, except blocks in either direction.
        return base_scope.where.not(id: blocked_person_ids) if agent && permitted_to?('list_person')

        # Unauthenticated users see public profiles the platform ceiling has not closed
        return base_scope.where(effective_public_query(scope.arel_table)) unless agent

        # Authenticated users can see:
        # 1. Their own profile
        # 2. Public profiles, within the platform ceiling
        # 3. People in their shared communities (if those people have privacy_community or higher)
        # Sharing a conversation grants identity only (see #show_identity?), never a listing.

        people_table = scope.arel_table

        # Start with public profiles
        query = effective_public_query(people_table)

        # Add own profile
        query = query.or(people_table[:id].eq(agent.id))

        # Add people in shared communities with community+ privacy
        if shared_community_member_ids.any?
          community_privacy_query = people_table[:privacy].in(%w[community public])
                                                          .and(people_table[:id].in(shared_community_member_ids))
          query = query.or(community_privacy_query)
        end

        excluded_ids = blocked_person_ids
        query = query.and(people_table[:id].not_in(excluded_ids)) if excluded_ids.any?

        base_scope.where(query).distinct
      end

      # Partners on this platform, for surfaces that may name them without listing them.
      def conversation_partners
        platform_scoped(scope).where(id: conversation_partner_ids)
      end

      # People sharing a conversation with the agent, minus blocks in either direction.
      def conversation_partner_ids
        return [] unless agent

        own = BetterTogether::ConversationParticipant.where(person_id: agent.id).select(:conversation_id)
        partners = BetterTogether::ConversationParticipant.where(conversation_id: own)
        partners.where.not(person_id: agent.id).distinct.pluck(:person_id) - blocked_person_ids
      end

      private

      # IDs of people the agent has blocked or who have blocked the agent.
      def blocked_person_ids
        blocked_ids = agent.person_blocks.pluck(:blocked_id)
        blocker_ids = BetterTogether::PersonBlock.where(blocked_id: agent.id).pluck(:blocker_id)
        blocked_ids + blocker_ids
      end

      def shared_community_member_ids # rubocop:todo Metrics/MethodLength
        return @shared_community_member_ids if defined?(@shared_community_member_ids)

        @shared_community_member_ids = if agent.present?
                                         # Get people who are members of communities that the current person is also a member of # rubocop:disable Layout/LineLength
                                         agent_community_ids = agent.person_community_memberships.active.pluck(:joinable_id)
                                         if agent_community_ids.any?
                                           BetterTogether::PersonCommunityMembership
                                             .active
                                             .where(joinable_id: agent_community_ids)
                                             .where.not(member_id: agent.id)
                                             .pluck(:member_id)
                                             .uniq
                                         else
                                           []
                                         end
                                       else
                                         []
                                       end
      end
    end

    # The people the actor may pick to invite or add: platform managers see the platform's members,
    # everyone else only the people they may see.
    class AssignableScope < Scope
      def resolve
        # Picker labels need only the name translations, not the rich text the parent scope preloads.
        return super.except(:includes).includes(:string_translations) unless manages_platform_people?

        platform_members.includes(:string_translations)
      end

      private

      # Checked against the platform being served: a role held on another platform does not count.
      def manages_platform_people?
        return false unless current_platform

        %w[manage_platform manage_platform_members manage_platform_roles manage_platform_settings].any? do |permission|
          permitted_to?(permission, current_platform)
        end
      end

      def platform_members
        members = scope.where(id: active_member_ids(BetterTogether::PersonPlatformMembership, current_platform))
        return members unless current_platform.host? && current_platform.community.present?

        members.or(scope.where(id: active_member_ids(BetterTogether::PersonCommunityMembership,
                                                     current_platform.community)))
      end

      def active_member_ids(memberships, joinable)
        memberships.active.where(joinable:).select(:member_id)
      end
    end

    private

    # Claiming ends the exemption at once. Managers and stewards edit unclaimed profiles; community
    # organizers do so only with the opt-in manage_unclaimed_profiles grant in one of the person's communities.
    def edits_unclaimed_profile?
      return false if record.claimed?

      platform_manager? || unclaimed_profile_manager?
    end

    def unclaimed_profile_manager?
      communities = [record.community, *record.member_communities].compact.uniq
      communities.any? { |community| permitted_to?('manage_unclaimed_profiles', community) }
    end

    def conversation_partner?
      return false unless agent && record.id != agent.id && record_on_current_platform?

      agent.block_related_person_ids.exclude?(record.id) && shares_conversation?
    end

    def shares_conversation?
      own = BetterTogether::ConversationParticipant.where(person_id: agent.id).select(:conversation_id)
      BetterTogether::ConversationParticipant.where(conversation_id: own, person_id: record.id).exists?
    end

    def visible_in_scope?
      self.class::Scope.new(user, BetterTogether::Person).resolve.where(id: record.id).exists?
    end
  end
end
