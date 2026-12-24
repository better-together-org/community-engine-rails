# frozen_string_literal: true

module BetterTogether
  # A short text comment posted on a commentable record (MVP: BetterTogether::Post).
  class Comment < PlatformRecord
    include BlockFilterable
    include Creatable
    include Reportable
    include Broadcastable
    include KeepsEvidence

    belongs_to :commentable, polymorphic: true
    belongs_to :hidden_by, class_name: 'BetterTogether::Person', optional: true

    validates :content, presence: true, length: { maximum: 10_000 }, unless: :removed?
    # Dynamic extension point, not a gem-owned allow-list: a host app opts a model into
    # comments by including BetterTogether::Commentable, nothing else. See
    # docs/developers/architecture/polymorphic_allowlist_extension_audit.md
    validates :commentable_type, inclusion: {
      in: ->(_record) { BetterTogether::Commentable.included_in_models.map(&:name) }
    }

    scope :oldest_first, -> { order(created_at: :asc) }

    # Open threads get new replies, and drop old words as soon as a reply is edited, hidden, restored or removed.
    after_create_commit -> { BetterTogether::CommentAppendJob.perform_later(self) }
    after_update_commit :broadcast_replacement, if: :words_or_visibility_changed?
    after_destroy_commit -> { broadcast_remove_to commentable }

    before_update :mark_edited, if: -> { content_changed? && !removed? }

    def to_s
      content
    end

    def hidden?
      hidden_at.present?
    end

    def removed?
      removed_at.present?
    end

    # The words go and a placeholder stays, so replies around it still make sense.
    def remove!
      update!(content: '', removed_at: Time.current)
    end

    def hide!(moderator)
      update!(hidden_at: Time.current, hidden_by: moderator)
    end

    def restore!
      update!(hidden_at: nil, hidden_by: nil)
    end

    # What may be repeated outside the thread (notices, mail): never the words of a hidden or removed reply.
    def shareable_content
      return I18n.t('better_together.comments.removed') if removed?

      hidden? ? I18n.t('better_together.comments.hidden') : content
    end

    def evidence_text
      content
    end

    def comments_stream_target
      commentable.comments_stream_target
    end

    # Single source of truth for this comment's own dom id, mirroring
    # Commentable#comments_stream_target — previously recomputed independently via
    # dom_id(comment)/dom_id(@comment) in _comment.html.erb,
    # CommentAddedNotifier#comment_url, and comment_mailer/added.html.erb.
    def anchor_id
      ActionView::RecordIdentifier.dom_id(self)
    end

    private

    def words_or_visibility_changed?
      saved_change_to_content? || saved_change_to_hidden_at? || saved_change_to_removed_at?
    end

    # Only the words are replaced, so each viewer keeps their own reply menu.
    def broadcast_replacement
      broadcast_replace_later_to commentable, target: ActionView::RecordIdentifier.dom_id(self, :body),
                                              partial: 'better_together/comments/body',
                                              locals: { comment: self, reveal: false }
    end

    def mark_edited
      self.edited_at = Time.current
    end
  end
end
