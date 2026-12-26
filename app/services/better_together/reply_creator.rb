# frozen_string_literal: true

module BetterTogether
  # The one place a reply is made. Web forms and reply by email call it; the API resource is authorized by
  # the same CommentPolicy and announces through it. The caller sets Current.platform.
  class ReplyCreator
    attr_reader :comment

    def initialize(commentable:, user:, **attributes)
      @user = user
      @comment = commentable.comments.new(**attributes, creator: user&.person)
    end

    # Raises Pundit::NotAuthorizedError when this person may not reply. Returns the comment, saved or not.
    def call
      raise Pundit::NotAuthorizedError unless CommentPolicy.new(@user, comment).create?

      self.class.announce(comment) if comment.save
      comment
    end

    # Notifies the commentable's credited authors (not just its creator row), except the replier and
    # anyone blocked either way.
    def self.announce(comment)
      watch_and_tell_watchers(comment)
      commentable = comment.commentable
      answered = tell_answered_author(comment)
      recipients = commentable.respond_to?(:agent_authors) ? commentable.agent_authors : [commentable.try(:creator)]
      recipients = recipients.compact.uniq - [comment.creator, answered]
      recipients.reject! { |recipient| comment.creator&.block_between?(recipient) }
      tell(comment, recipients)
    end

    # Whoever wrote the answered reply hears that it was answered, once, even if they also wrote the post.
    def self.tell_answered_author(comment)
      person = comment.reply_to&.creator
      return unless person && may_tell?(person, comment)

      tell(comment, [person], answered: true)
      person
    end

    def self.may_tell?(person, comment)
      return false if person == comment.creator || comment.creator&.block_between?(person)

      person.user.present? && CommentPolicy.new(person.user, comment).show?
    end

    def self.tell(comment, recipients, answered: false)
      return if recipients.empty?

      # The API and reply by email save inside a transaction; a worker must not look before it commits.
      ActiveRecord.after_all_transactions_commit do
        CommentAddedNotifier.with(record: comment, comment:, answered:).deliver_later(recipients)
      end
    end

    # Replying watches the post (unless the person stopped before); other watchers hear about the reply.
    def self.watch_and_tell_watchers(comment)
      post = comment.commentable
      return unless post.is_a?(BetterTogether::Post)

      BetterTogether::Follow.watch!(comment.creator, post)
      ActiveRecord.after_all_transactions_commit { BetterTogether::FollowNoticeJob.perform_later(comment) }
    end
    private_class_method :watch_and_tell_watchers
    private_class_method :tell_answered_author, :may_tell?, :tell
  end
end
