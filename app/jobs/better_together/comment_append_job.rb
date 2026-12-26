# frozen_string_literal: true

module BetterTogether
  # Appends a new reply to open threads. The partial needs the engine's view helpers, which the host
  # application's bare renderer (used by Turbo's own broadcast jobs) does not have.
  class CommentAppendJob < ApplicationJob
    queue_as :notifications
    discard_on ActiveJob::DeserializationError

    def perform(comment)
      return if comment.held?

      html = BetterTogether::ApplicationController.render(partial: 'better_together/comments/thread',
                                                          locals: { comment:, live: true })
      # A plain append would replace a thread already on the page, dropping the answers under it.
      Turbo::StreamsChannel.broadcast_action_to(comment.commentable, action: :append_once,
                                                                     target: comment.thread_stream_target, content: html)
    end
  end
end
