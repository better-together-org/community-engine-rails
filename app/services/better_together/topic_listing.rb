# frozen_string_literal: true

module BetterTogether
  # Orders posts as discussion topics and summarises their replies, counting only what the viewer may read.
  # Mirrors CommentPolicy#show? in SQL; spec/services/better_together/topic_listing_spec.rb keeps them in step.
  class TopicListing
    Summary = Data.define(:replies, :last_activity_at, :posters)
    POSTERS_SHOWN = 4

    def initialize(user:, platform: Current.platform)
      @agent = user&.person
      @platform = platform
    end

    # Pinned first, then whatever was most recently written to. `posts` is already authorized and filtered.
    def order(posts)
      ids = matching_ids(posts)
      activity = latest_replies(ids).as('topic_activity')

      BetterTogether::Post.where(id: ids)
                          .joins(activity_join(activity))
                          .order(table[:pinned_at].desc.nulls_last, last_activity(activity).desc, table[:id].asc)
    end

    def summaries(posts)
      replies = visible_replies(posts.map(&:id)).reorder(:created_at).pluck(:commentable_id, :creator_id, :created_at)
      by_post = replies.group_by(&:first)
      people = posters_by_id(by_post.values)

      posts.to_h { |post| [post.id, summary(post, by_post.fetch(post.id, []), people)] }
    end

    private

    attr_reader :agent, :platform

    def table
      BetterTogether::Post.arel_table
    end

    def matching_ids(posts)
      posts.except(:order, :limit, :offset).reselect(table[:id])
    end

    def activity_join(activity)
      table.outer_join(activity).on(activity[:commentable_id].eq(table[:id])).join_sources
    end

    def summary(post, replies, people)
      Summary.new(
        replies: replies.size,
        last_activity_at: replies.last&.last || post.published_at || post.created_at,
        posters: recent_poster_ids(replies).filter_map { |id| people[id] }
      )
    end

    def recent_poster_ids(replies)
      replies.reverse.filter_map { |reply| reply[1] }.uniq.first(POSTERS_SHOWN)
    end

    def posters_by_id(groups)
      ids = groups.flat_map { |replies| recent_poster_ids(replies) }.uniq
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
                                              commentable_id: post_ids)
                                       .where.not(commentable_id: closed_to_viewer)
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
