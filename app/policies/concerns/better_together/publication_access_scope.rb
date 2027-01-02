# frozen_string_literal: true

module BetterTogether
  # Scope helpers shared by the publication record policies.
  module PublicationAccessScope
    include PlatformEditorialContent

    private

    # Ids of this platform's publications whose drafts and private records the actor may see.
    def managed_publication_ids
      publications = platform_scoped(BetterTogether::Publication.all)
      communities = managed_community_ids
      communities |= platform_editorial_community_ids if platform_content_manager?
      publications.where(community_id: communities).select(:id)
    end

    def managed_community_ids
      return [] unless agent

      agent.person_community_memberships.active.map(&:joinable)
           .select { |community| permitted_to?('manage_community_content', community) }
           .map(&:id)
    end

    def platform_content_manager?
      permitted_to?('manage_platform_settings', current_platform) || permitted_to?('manage_platform', current_platform)
    end

    # Published records the actor may read, before parents are considered. Members also read
    # their community's community-level records; a platform manager, any that is not private.
    def published_and_visible(table, in_member_communities)
      published = platform_scoped.published
      choices = [published.where(visible_privacy_query(table)),
                 published.where(effective_community_query(table)).merge(in_member_communities)]
      choices << published.where.not(privacy: 'private') if platform_content_manager?

      choices.map { |choice| platform_scoped.where(id: choice.select(:id)) }.reduce(:or)
    end

    def member_community_ids
      return [] unless agent

      agent.person_community_memberships.active.pluck(:joinable_id)
    end
  end
end
