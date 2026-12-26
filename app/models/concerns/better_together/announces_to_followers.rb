# frozen_string_literal: true

module BetterTogether
  # A post watched by whoever wrote it, and announced to category followers once it is published.
  # A planted or mirrored post arrives already marked as announced, so it is silent.
  module AnnouncesToFollowers
    extend ActiveSupport::Concern

    included do
      include BetterTogether::Followable

      after_commit :watch_own_post, on: :create
      after_commit :queue_follower_notices, on: %i[create update], if: :saved_change_to_published_at?
    end

    private

    def watch_own_post
      BetterTogether::Follow.watch!(creator, self) if creator && followers_notified_at.nil?
    end

    # A scheduled post is announced when its time comes.
    def queue_follower_notices
      return unless published_at && followers_notified_at.nil?

      BetterTogether::FollowNoticeJob.set(wait_until: [published_at, Time.current].max).perform_later(self)
    end
  end
end
