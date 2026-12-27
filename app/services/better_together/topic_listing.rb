# frozen_string_literal: true

module BetterTogether
  # Orders posts as discussion topics and summarises their replies. Never counts what the viewer may not read, and
  # leaves hidden and removed replies out for everyone, so a hidden reply cannot move a topic up the list.
  # Mirrors CommentPolicy#show? in SQL; spec/services/better_together/topic_listing_spec.rb keeps them in step.
  class TopicListing
    Summary = Data.define(:replies, :last_activity_at, :posters)
    POSTERS_SHOWN = 4

    def initialize(user:, platform: Current.platform)
      @agent = user&.person
      @platform = platform
    end

    # Whatever was most recently written to, after pins when `pins_first` (a pin belongs to its community).
    # `posts` is already authorized and filtered; drafts and scheduled posts are not topics yet.
    def order(posts, pins_first: true)
      ids = matching_ids(posts)
      activity = latest_replies(ids).as('topic_activity')

      published(ids).joins(activity_join(activity)).order(*ordering(activity, pins_first))
    end

    # `posters: false` skips loading people when only the figures are wanted.
    def summaries(posts, posters: true)
      by_post = reply_tallies(posts.map(&:id))
      people = posters ? posters_by_id(posts, by_post) : {}

      posts.to_h { |post| [post.id, summary(post, by_post.fetch(post.id, []), people)] }
    end

    # Ids of readable replies written after each post was last read, oldest first, leaving out `excluding`'s own.
    def replies_since(read_at, excluding:)
      return {} if read_at.empty?

      rows = replies_after_earliest(read_at)
      unread = rows.select { |post_id, _, at, writer| at > read_at[post_id] && writer != excluding.id }
      unread.group_by(&:first).transform_values { |group| group.map { |row| row[1] } }
    end

    private

    attr_reader :agent, :platform

    def table
      BetterTogether::Post.arel_table
    end

    def replies_after_earliest(read_at)
      visible_replies(read_at.keys).where(created_at: read_at.values.min..)
                                   .reorder(:created_at).pluck(:commentable_id, :id, :created_at, :creator_id)
    end

    def published(ids)
      BetterTogether::Post.where(id: ids).where(table[:published_at].lteq(Time.current))
    end

    def ordering(activity, pins_first)
      latest_first = [last_activity(activity).desc, table[:id].asc]
      pins_first ? [table[:pinned_at].desc.nulls_last, *latest_first] : latest_first
    end

    def matching_ids(posts)
      posts.except(:order, :limit, :offset).reselect(table[:id])
    end

    def activity_join(activity)
      table.outer_join(activity).on(activity[:commentable_id].eq(table[:id])).join_sources
    end

    # Per post, one [writer, replies, latest] row for each writer, most recent first.
    def reply_tallies(post_ids)
      scope = visible_replies(post_ids).reorder(nil).group(:commentable_id, :creator_id)
      counts = scope.count
      latest = scope.maximum(:created_at)

      latest.sort_by { |_, at| at }.reverse
            .group_by { |(post_id, _), _| post_id }
            .transform_values { |rows| rows.map { |key, at| [key.last, counts[key], at] } }
    end

    def summary(post, tallies, people)
      Summary.new(
        replies: tallies.sum { |tally| tally[1] },
        last_activity_at: tallies.first&.last || post.published_at || post.created_at,
        posters: people.empty? ? [] : recent_poster_ids(tallies, post).filter_map { |id| people[id] }
      )
    end

    # The post's authors are shown separately, so they do not take a replier's place.
    def recent_poster_ids(tallies, post)
      (tallies.filter_map(&:first) - post.agent_authors.map(&:id)).first(POSTERS_SHOWN)
    end

    def posters_by_id(posts, replies_by_post)
      ids = posts.flat_map { |post| recent_poster_ids(replies_by_post.fetch(post.id, []), post) }.uniq
      BetterTogether::Person.where(id: ids)
                            .includes(:string_translations, profile_image_attachment: :blob)
                            .index_by(&:id)
    end

    def latest_replies(ids)
      comments = BetterTogether::Comment.arel_table
      visible_replies(ids).reorder(nil)
                          .group(comments[:commentable_id])
                          .select(comments[:commentable_id], comments[:created_at].maximum.as('last_reply_at'))
                          .arel
    end

    def last_activity(activity)
      Arel::Nodes::NamedFunction.new('COALESCE', [activity[:last_reply_at], table[:published_at], table[:created_at]])
    end

    def visible_replies(post_ids)
      replies = BetterTogether::Comment.where(platform_id: platform&.id, commentable_type: BetterTogether::Post.name,
                                              commentable_id: post_ids, hidden_at: nil, removed_at: nil)
                                       .where.not(commentable_id: closed_to_viewer)
      replies = BetterTogether::Comment.without_held(replies, except_author: agent)
      agent ? replies.excluding_blocked_for(agent) : replies
    end

    # Posts whose replies are for community members only, where the viewer is not one.
    def closed_to_viewer
      members_only = BetterTogether::CommentConfig.where(platform_id: platform&.id, visibility: 'community',
                                                         commentable_type: BetterTogether::Post.name)
      restricted = BetterTogether::Post.where(id: members_only.select(:commentable_id))
      restricted.where.not(id: restricted.where(community_id: member_community_ids)).select(:id)
    end

    # A post with no community of its own answers to the platform's.
    def member_community_ids
      @member_community_ids ||= begin
        ids = agent ? agent.person_community_memberships.active.pluck(:joinable_id) : []
        ids.include?(platform&.community_id) ? ids + [nil] : ids
      end
    end
  end
end
