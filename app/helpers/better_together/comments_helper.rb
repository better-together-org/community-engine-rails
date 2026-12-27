# frozen_string_literal: true

module BetterTogether
  # Helper methods for rendering comment moderation controls safely both in a
  # normal request/view context and in the bare renderer Turbo uses for
  # background broadcast_append_to/broadcast_remove_to jobs (no Warden/current_user
  # there — see ApplicationHelper#safe_current_user/#safe_current_person).
  module CommentsHelper
    # Deeper answers stay at this level, so a long chain cannot overflow the page or its rendering.
    MAX_THREAD_DEPTH = 8

    # Groups replies by the one they answer; nil holds those that answer none the viewer can see.
    def comment_threads(comments)
      parents = {}
      depths = {}
      comments.to_a.sort_by(&:created_at).group_by do |comment|
        parent = shallow_parent(comment.reply_to_id, parents, depths)
        depths[comment.id] = parent ? depths[parent] + 1 : 0
        parents[comment.id] = parent
      end
    end

    # The answered reply when it is listed and shallow enough, otherwise its nearest ancestor that is.
    def shallow_parent(id, parents, depths)
      id = nil unless depths.key?(id)
      id = parents[id] while id && depths[id] >= MAX_THREAD_DEPTH
      id
    end
    private :shallow_parent

    def reply_total(comment, children)
      children.fetch(comment.id, []).sum { |answer| 1 + reply_total(answer, children) }
    end

    def rich_replies?
      user = safe_current_user
      user.present? && BetterTogether::FeatureGate.enabled?('rich_replies', actor: user)
    end

    def comment_action_items(comment)
      user = safe_current_user
      return [] unless user.present? && safe_current_person.present?

      policy = BetterTogether::CommentPolicy.new(user, comment)
      [
        (reply_to_comment_action_item(comment) if answerable?(user, comment)),
        (edit_comment_action_item(comment) if policy.update?),
        (hide_comment_action_item(comment) if policy.hide?),
        (delete_comment_action_item(comment) if policy.destroy?)
      ].compact
    end

    # Returns a symbol explaining why the current person can't post a new comment on
    # `commentable`, or nil if they can. Only called once the caller has already
    # confirmed the comment thread itself is visible to them (comment_visibility
    # permits) — this is about the *create*-specific gate, not thread visibility.
    # One place to compute this instead of the view re-deriving policy state ad hoc
    # across several if/elsif branches.
    def comment_denial_reason(commentable)
      return nil if policy(BetterTogether::Comment.new(commentable:)).create?
      return :sign_in_required unless current_user.present?
      return :locked if commentable.try(:locked?)

      permission_reason = comment_permission_denial_reason(commentable)
      return permission_reason if permission_reason
      return :publishing_agreement_required if current_person_missing_publishing_agreement?

      :sign_in_required
    end

    private

    def comment_permission_denial_reason(commentable)
      return unless commentable.respond_to?(:comment_permission)

      case commentable.comment_permission
      when 'disabled' then :disabled
      when 'community' then :community_required
      end
    end

    # A person may answer a visible reply wherever they could post a new one.
    def answerable?(user, comment)
      return false if comment.hidden? || comment.removed?

      # One answer per discussion, however many replies it has.
      @answerable ||= {}
      @answerable.fetch(comment.commentable_id) do
        probe = BetterTogether::Comment.new(commentable: comment.commentable)
        @answerable[comment.commentable_id] = BetterTogether::CommentPolicy.new(user, probe).create?
      end
    end

    def reply_to_comment_action_item(comment)
      { id: 'answer', href: polymorphic_path(comment.commentable, reply_to: comment.id, anchor: 'new_comment'),
        icon: 'fa-reply', label: t('better_together.comments.answer') }
    end

    def edit_comment_action_item(comment)
      { id: 'edit', href: edit_comment_path(comment), icon: 'fa-pen', label: t('better_together.comments.edit'),
        data: { turbo_frame: dom_id(comment, :body) } }
    end

    def hide_comment_action_item(comment)
      action = comment.hidden? ? 'restore' : 'hide'
      { id: action, href: public_send("#{action}_comment_path", comment),
        icon: comment.hidden? ? 'fa-eye' : 'fa-eye-slash', label: t("better_together.comments.#{action}"),
        data: { turbo_method: :patch } }
    end

    def delete_comment_action_item(comment)
      {
        id: 'delete',
        href: comment_path(comment),
        icon: 'fa-trash-can',
        label: t('better_together.comments.delete', default: 'Delete comment'),
        data: { turbo_method: :delete, turbo_confirm: t('globals.confirm_delete') }
      }
    end
  end
end
