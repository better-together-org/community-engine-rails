# frozen_string_literal: true

module BetterTogether
  # Tells followers about a newly published post or a new reply, once. The notice carries the post's title
  # and a link, never the words written, so later hiding or removal is respected.
  class FollowNoticeJob < ApplicationJob
    queue_as :notifications

    def perform(record)
      Current.platform = record.platform
      record.is_a?(BetterTogether::Post) ? announce_post(record) : announce_reply(record)
    end

    private

    def announce_post(post)
      return unless announceable?(post)
      return unless claim?(post)

      tell_category_followers(post)
    end

    # A failed send gives the claim back, so the retry still tells followers.
    def tell_category_followers(post)
      told = false
      people = post.categories.flat_map { |category| post_followers(post, category) }.uniq
      notify(post, post, people, 'new_post')
      told = true
    ensure
      release_claim(post) unless told
    end

    def release_claim(post)
      BetterTogether::Post.where(id: post.id).update_all(followers_notified_at: nil) # rubocop:disable Rails/SkipsModelValidations
    end

    def announceable?(post)
      post.published_at.present? && post.published_at <= Time.current && post.followers_notified_at.nil? && !post.mirrored?
    end

    # Only one job wins, so a retry or a second change sends nothing more.
    def claim?(post)
      BetterTogether::Post.where(id: post.id, followers_notified_at: nil)
                          .update_all(followers_notified_at: Time.current) == 1 # rubocop:disable Rails/SkipsModelValidations
    end

    def post_followers(post, category)
      return [] unless post.community

      BetterTogether::FollowAudience.new(post, actor: post.creator, excluding: post.agent_authors,
                                               follows: BetterTogether::Follow.of(category, community: post.community)).people
    end

    # The post's authors already get the comment notice, so they are not told twice.
    def announce_reply(comment)
      post = comment.commentable
      return unless post.is_a?(BetterTogether::Post) && !comment.hidden? && !comment.removed?
      return if Noticed::Event.exists?(type: 'BetterTogether::NoticeNotifier', record: comment)

      notify(comment, post, watchers(comment, post), 'new_reply')
    end

    # Authors get the comment notice, and the answered reply's author the reply notice.
    def watchers(comment, post)
      told = [post.creator, *post.agent_authors, comment.try(:reply_to)&.creator].compact
      BetterTogether::FollowAudience.new(comment, actor: comment.creator, excluding: told,
                                                  follows: BetterTogether::Follow.of(post)).people
    end

    def notify(record, post, people, event)
      return if people.empty?

      notifier = BetterTogether::NoticeNotifier.with(
        record:, kind: 'followed', platform: record.platform, community: post.community, url: url_for(record, post),
        subject: texts("better_together.follows.notices.#{event}.subject", post),
        body: texts("better_together.follows.notices.#{event}.body", post)
      )
      dispatch(notifier.deliver(people, enqueue_job: false))
    end

    # Notices that cannot be queued are removed, so a retry sends them once rather than twice or never.
    def dispatch(event)
      return unless event&.persisted?

      begin
        queued = false
        Noticed::EventJob.perform_later(event)
        queued = true
      ensure
        event.destroy! unless queued
      end
    end

    def texts(key, post)
      I18n.available_locales.to_h do |locale|
        I18n.with_locale(locale) { [locale.to_s, I18n.t(key, title: post.title)] }
      end
    end

    def url_for(record, post)
      path = BetterTogether::Engine.routes.url_helpers.post_path(post, locale: I18n.default_locale)
      anchor = "##{record.anchor_id}" if record.is_a?(BetterTogether::Comment)
      "#{post.platform.resolved_host_url.to_s.chomp('/')}#{path}#{anchor}"
    end
  end
end
