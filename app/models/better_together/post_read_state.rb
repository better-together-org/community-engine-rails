# frozen_string_literal: true

module BetterTogether
  # When a person last read a discussion. It is theirs alone: nobody else can see what they have read.
  class PostReadState < PlatformRecord
    belongs_to :person, class_name: 'BetterTogether::Person'
    belongs_to :post, class_name: 'BetterTogether::Post'

    validates :last_read_at, presence: true
    validates :post_id, uniqueness: { scope: %i[person_id platform_id] }

    before_validation -> { self.last_read_at ||= Time.current }

    # Marks the post read now. One statement, so two tabs reading at once cannot collide.
    def self.read!(person, post)
      mark = { person_id: person.id, post_id: post.id, platform_id: post.platform_id, last_read_at: Time.current }
      upsert(mark, unique_by: %i[person_id post_id platform_id]) # rubocop:disable Rails/SkipsModelValidations
    end

    def self.last_read_at(person, post)
      where(person:, post:, platform_id: post.platform_id).pick(:last_read_at)
    end
  end
end
