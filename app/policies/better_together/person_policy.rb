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

    # Gate for the record's attached media (ActiveStorageSecurity#enforce_download_policy!): the same
    # audience as the record itself. Without this method the gate lets any signed-in user through.
    def download?
      show?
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

        # Unauthenticated users can only see public profiles
        return base_scope.privacy_public unless agent

        # Authenticated users can see:
        # 1. Their own profile
        # 2. Public profiles
        # 3. People in their shared communities (if those people have privacy_community or higher)
        # 4. People they have direct interactions with (blocked, conversations, etc.)

        people_table = scope.arel_table

        # Start with public profiles
        query = people_table[:privacy].eq('public')

        # Add own profile
        query = query.or(people_table[:id].eq(agent.id))

        # Add people in shared communities with community+ privacy
        if shared_community_member_ids.any?
          community_privacy_query = people_table[:privacy].in(%w[community public])
                                                          .and(people_table[:id].in(shared_community_member_ids))
          query = query.or(community_privacy_query)
        end

        # Add people with direct interactions (blocked users, conversation participants, etc.)
        query = query.or(people_table[:id].in(interaction_person_ids)) if interaction_person_ids.any?

        excluded_ids = blocked_person_ids
        query = query.and(people_table[:id].not_in(excluded_ids)) if excluded_ids.any?

        base_scope.where(query).distinct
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

      def interaction_person_ids # rubocop:todo Metrics/MethodLength
        return @interaction_person_ids if defined?(@interaction_person_ids)

        @interaction_person_ids = if agent.present?
                                    ids = []

                                    # People in conversations with the current user, excluding blocked people
                                    if defined?(BetterTogether::Conversation) && defined?(BetterTogether::ConversationParticipant)
                                      conversation_ids = BetterTogether::ConversationParticipant
                                                         .where(person_id: agent.id)
                                                         .pluck(:conversation_id)
                                      if conversation_ids.any?
                                        participant_ids = BetterTogether::ConversationParticipant
                                                          .where(conversation_id: conversation_ids)
                                                          .where.not(person_id: agent.id)
                                                          .pluck(:person_id)
                                        ids.concat(participant_ids)
                                      end
                                    end

                                    ids.uniq
                                  else
                                    []
                                  end
      end
    end

    # The people the actor may pick to invite or add: platform managers see the platform's members,
    # everyone else only the people they may see.
    class AssignableScope < Scope
      def resolve
        return super unless manages_platform_people?

        scope.where(id: platform_member_ids).includes(:string_translations)
      end

      private

      def manages_platform_people?
        %w[manage_platform manage_platform_members manage_platform_roles manage_platform_settings].any? do |permission|
          permitted_to?(permission)
        end
      end

      def platform_member_ids
        platform = Current.platform || BetterTogether::Platform.find_by(host: true)
        return [] unless platform

        ids = BetterTogether::PersonPlatformMembership.active.where(joinable: platform).pluck(:member_id)
        return ids unless platform.host? && platform.community.present?

        ids | BetterTogether::PersonCommunityMembership.active.where(joinable: platform.community).pluck(:member_id)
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

    def visible_in_scope?
      self.class::Scope.new(user, BetterTogether::Person).resolve.where(id: record.id).exists?
    end
  end
end
