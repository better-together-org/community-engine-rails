# frozen_string_literal: true

module BetterTogether
  # Access control for comments
  class CommentPolicy < PlatformRecordPolicy
    include SelfServicePublishablePolicy

    def show?
      commentable = record.commentable
      return false unless commentable

      commentable_visible_to_agent?(commentable) && commentable_visibility_permits?(commentable) &&
        hidden_reply_permits?
    end

    def create?
      return false unless user.present?
      return false if blocked_by_commentable_creator?
      return false unless agreed_to_publish?
      return false unless show?
      return false if answers_withdrawn_reply?

      # No manager bypass here, deliberately: platform/community managers are subject to
      # the same posting rule as everyone else. Their destroy? moderation rights over
      # other people's comments are unaffected.
      !locked? && commentable_accepts_new_comments?(record.commentable)
    end
    alias new? create?

    # Only the author, only while the words are still theirs to change, and only where they could still post:
    # otherwise an old reply would be a way to keep writing after being blocked or shut out.
    def update?
      creator_of?(record) && !record.hidden? && !record.removed? && create?
    end
    alias edit? update?

    def destroy?
      !record.removed? && (creator_of?(record) || community_content_manager? || platform_manager?)
    end

    def hide?
      !record.removed? && moderator?
    end
    alias restore? hide?

    # Manages the post's community, or the platform, and can read the post.
    def moderator?
      return false unless user.present? && record.commentable

      (platform_manager? || post_community_manager?) && commentable_visible_to_agent?(record.commentable)
    end

    # Scope for resolving visible comments
    class Scope < PlatformRecordPolicy::Scope
      def resolve
        # Richer than plain include_creator: the comment list renders each creator via
        # the people/mention partial, which needs the creator's translated slug (for
        # person_path) and profile image — same shape as ConversationPolicy::Scope's
        # participant eager-loading, to avoid an N+1 per comment on both fronts.
        base = platform_scoped.oldest_first.includes(:rich_text_rich_content,
                                                     creator: [:string_translations, { profile_image_attachment: :blob }],
                                                     reply_to: { creator: :string_translations })
        base = base.excluding_blocked_for(agent) if agent
        restrict_to_visible_and_permitted(base)
      end

      private

      # Comments are polymorphic, so this can't be one generic SQL join across arbitrary
      # commentable-type policy scopes. In practice a query is already scoped to a single
      # commentable (e.g. policy_scope(post.comments)), so resolving the small set of
      # distinct (type, id) pairs actually present in the relation — not the whole class
      # table — keeps this correct without loading every comment row into memory.
      # Delegates to CommentPolicy#show? (via a transient, unsaved Comment) so the
      # visibility rule has exactly one implementation.
      def restrict_to_visible_and_permitted(relation)
        pairs = relation.unscope(:order).distinct.pluck(:commentable_type, :commentable_id)
        allowed_pairs = pairs.select { |type, id| commentable_pair_permitted?(type, id) }
        return relation.none if allowed_pairs.empty?

        relation.where(allowed_pairs_condition(relation, allowed_pairs))
                .where(unhidden_condition(relation, allowed_pairs))
      end

      # Hidden replies are listed only to their author and to the moderators of the commented record.
      def unhidden_condition(relation, pairs)
        table = relation.arel_table
        condition = table[:hidden_at].eq(nil)
        condition = condition.or(table[:creator_id].eq(agent.id)) if agent
        moderated = pairs.select { |type, id| pair_policy(type, id)&.moderator? }
        moderated.empty? ? condition : condition.or(allowed_pairs_condition(relation, moderated))
      end

      def allowed_pairs_condition(relation, allowed_pairs)
        table = relation.arel_table
        # One list per type: a condition per record grows too deep for a whole platform's export.
        allowed_pairs
          .group_by(&:first)
          .map { |type, pairs| table[:commentable_type].eq(type).and(table[:commentable_id].in(pairs.map(&:last))) }
          .reduce(:or)
      end

      def commentable_pair_permitted?(type, id)
        pair_policy(type, id)&.show? || false
      end

      def pair_policy(type, id)
        @pair_policies ||= {}
        @pair_policies.fetch([type, id]) do
          commentable = type.safe_constantize&.find_by(id: id)
          policy = commentable && CommentPolicy.new(user, BetterTogether::Comment.new(commentable:))
          @pair_policies[[type, id]] = policy
        end
      end
    end

    private

    def community_content_manager?
      target_community = resolved_community_for(record.commentable)
      return false unless target_community

      permitted_to?('manage_community_content', target_community)
    end

    def hidden_reply_permits?
      !record.hidden? || creator_of?(record) || moderator?
    end

    def agreed_to_publish?
      platform_manager? || accepted_content_publishing_agreement?
    end

    # Only a new answer is refused; one written before stays editable.
    def answers_withdrawn_reply?
      record.new_record? && (record.reply_to&.hidden? || record.reply_to&.removed?)
    end

    def locked?
      record.commentable.try(:locked_at).present?
    end

    def post_community_manager?
      community = record.commentable.try(:community) || record.commentable.try(:platform)&.community
      community.present? && permitted_to?('manage_community_content', community)
    end

    def blocked_by_commentable_creator?
      return false unless agent
      return false unless record.commentable.respond_to?(:creator_id) && record.commentable.creator_id

      agent.blockers.exists?(id: record.commentable.creator_id)
    end

    def commentable_visible_to_agent?(commentable)
      Pundit.policy_scope(user, commentable.class)&.where(id: commentable.id)&.exists? || false
    end

    def commentable_visibility_permits?(commentable)
      return true unless commentable.respond_to?(:comment_visibility)
      return true unless commentable.comment_visibility == 'community'

      member_of_resolved_community?(commentable)
    end

    def commentable_accepts_new_comments?(commentable)
      return true unless commentable.respond_to?(:comment_permission)

      case commentable.comment_permission
      when 'disabled' then false
      when 'community' then member_of_resolved_community?(commentable)
      else true
      end
    end
  end
end
