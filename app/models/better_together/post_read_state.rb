# frozen_string_literal: true

module BetterTogether
  # When a person last read a discussion. It is theirs alone: nobody else can see what they have read.
  class PostReadState < PlatformRecord
    belongs_to :person, class_name: 'BetterTogether::Person'
    belongs_to :post, class_name: 'BetterTogether::Post'

    validates :last_read_at, presence: true
    validates :post_id, uniqueness: { scope: %i[person_id platform_id] }

    before_validation -> { self.last_read_at ||= Time.current }

    # Marks the post read now and returns when it was read before, or nil the first time.
    def self.read!(person, post)
      state = find_or_initialize_by(person:, post:, platform: post.platform)
      earlier = state.last_read_at
      state.update!(last_read_at: Time.current)
      earlier
    rescue ActiveRecord::RecordNotUnique
      retry
    end
  end
end
