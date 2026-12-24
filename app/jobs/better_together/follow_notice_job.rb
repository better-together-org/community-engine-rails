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

      people = post.categories.flat_map { |category| post_followers(post, category) }.uniq
      notify(post, post, people, 'new_post')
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

      authors = [post.creator, *post.agent_authors].compact
      people = BetterTogether::FollowAudience.new(comment, actor: comment.creator, excluding: authors,
                                                           follows: BetterTogether::Follow.of(post)).people
      notify(comment, post, people, 'new_reply')
    end

    def notify(record, post, people, event)
      return if people.empty?

      BetterTogether::NoticeNotifier.with(
        record:, kind: 'followed', platform: record.platform, community: post.community, url: url_for(record, post),
        subject: texts("better_together.follows.notices.#{event}.subject", post),
        body: texts("better_together.follows.notices.#{event}.body", post)
      ).deliver_later(people)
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
