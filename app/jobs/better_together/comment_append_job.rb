# frozen_string_literal: true

module BetterTogether
  # Appends a new reply to open threads. The partial needs the engine's view helpers, which the host
  # application's bare renderer (used by Turbo's own broadcast jobs) does not have.
  class CommentAppendJob < ApplicationJob
    queue_as :notifications
    discard_on ActiveJob::DeserializationError

    def perform(comment)
      html = BetterTogether::ApplicationController.render(partial: 'better_together/comments/comment',
                                                          locals: { comment: })
      Turbo::StreamsChannel.broadcast_append_to(comment.commentable, target: comment.comments_stream_target,
                                                                     content: html)
    end
  end
end
