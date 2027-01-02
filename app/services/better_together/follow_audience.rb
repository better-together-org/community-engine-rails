# frozen_string_literal: true

module BetterTogether
  # Who is told about a new post or reply: followers who are still members here, may read it, and are not
  # blocked either way. Never the person who wrote it.
  class FollowAudience
    def initialize(record, follows:, actor:, excluding: [])
      @record = record
      @follows = follows
      @excluding = [actor, *excluding].compact
    end

    def people
      found = candidates.includes(:user).to_a.select(&:user)
      keys = access_keys(found.map(&:id))
      readable = {}
      # People with the same access to this record get the same answer, so the policy runs once for each kind.
      found.select { |person| readable.fetch(keys[person.id]) { |key| readable[key] = readable_by?(person.user) } }
    end

    private

    attr_reader :record, :follows, :excluding

    def candidates
      BetterTogether::NoticeAudience.for(record.platform)
                                    .where(id: follows.following.where(platform_id: record.platform_id).select(:person_id))
                                    .where.not(id: excluding.map(&:id) + blocked_either_way)
    end

    def blocked_either_way
      ids = excluding.map(&:id)
      BetterTogether::PersonBlock.where(blocker_id: ids).pluck(:blocked_id) |
        BetterTogether::PersonBlock.where(blocked_id: ids).pluck(:blocker_id)
    end

    # Everything about a person that PostPolicy and CommentPolicy read for this record: their memberships here,
    # whether they wrote or edit the post, and which of its writers they block. A new rule that reads
    # something else about the person must be added here.
    def access_keys(ids)
      post = record.is_a?(BetterTogether::Comment) ? record.commentable : record
      writers = [post.creator_id, *post.authorships.map(&:author_id)].compact
      roles = roles_by_person(ids, post)
      blocked = blocked_writers_by_person(ids, writers)

      ids.index_with { |id| [roles[id], blocked[id], (id if writers.include?(id))] }
    end

    def blocked_writers_by_person(ids, writers)
      grouped(BetterTogether::PersonBlock.where(blocker_id: ids, blocked_id: writers).pluck(:blocker_id, :blocked_id))
    end

    # Rows that start with a person id, as that person's sorted remainder.
    def grouped(rows)
      rows.group_by(&:first).transform_values { |own| own.map { |row| row.drop(1) }.sort }
    end

    def roles_by_person(ids, post)
      communities = [post.community_id, record.platform.community_id].compact
      rows = [[BetterTogether::PersonPlatformMembership, record.platform_id],
              [BetterTogether::PersonCommunityMembership, communities]].flat_map do |memberships, joinable_ids|
        memberships.active.where(member_id: ids, joinable_id: joinable_ids).pluck(:member_id, :joinable_id, :role_id)
      end
      grouped(rows)
    end

    # Checks only this record: the comment scope would inspect every discussion on the site.
    def readable_by?(user)
      return BetterTogether::CommentPolicy.new(user, record).show? if record.is_a?(BetterTogether::Comment)

      Pundit.policy_scope!(user, BetterTogether::Post.where(id: record.id)).exists?
    end
  end
end
