# frozen_string_literal: true

module BetterTogether
  # What a signed-in person has not yet read among a page of discussions. Counts only replies they may read,
  # through TopicListing, and never their own.
  class UnreadMarks
    Mark = Data.define(:new_topic, :unread, :first_unread_id)
    NONE = Mark.new(new_topic: false, unread: 0, first_unread_id: nil)
    # A topic never opened counts as new for this long after it is published.
    NEW_FOR = 30.days

    def initialize(user:, platform: Current.platform)
      @person = user&.person
      @platform = platform
      @listing = BetterTogether::TopicListing.new(user:, platform:)
    end

    def for(posts)
      return {} unless person

      read_at = read_times(posts)
      replies = listing.replies_since(read_at, excluding: person)

      posts.to_h { |post| [post.id, mark(post, read_at[post.id], replies.fetch(post.id, []))] }
    end

    private

    attr_reader :person, :platform, :listing

    def read_times(posts)
      BetterTogether::PostReadState.where(person:, platform:, post_id: posts.map(&:id))
                                   .pluck(:post_id, :last_read_at).to_h
    end

    def mark(post, read, unread_ids)
      Mark.new(new_topic: read.nil? && fresh?(post), unread: unread_ids.size, first_unread_id: unread_ids.first)
    end

    def fresh?(post)
      post.published_at.present? && post.published_at > NEW_FOR.ago && post.creator_id != person.id
    end
  end
end
