# frozen_string_literal: true

module BetterTogether
  # Who is told about a new post or reply: followers who are still members here, may read it, and are not
  # blocked either way. Never the person who wrote it.
  class FollowAudience
    def initialize(record, follows:, actor:, excluding: [])
      @record = record
      @follows = follows
      @excluding = [actor, *excluding].compact
    end

    def people
      candidates.select { |person| may_hear?(person) }
    end

    private

    attr_reader :record, :follows, :excluding

    def candidates
      BetterTogether::NoticeAudience.for(record.platform)
                                    .where(id: follows.following.where(platform_id: record.platform_id).select(:person_id))
                                    .where.not(id: excluding.map(&:id))
    end

    def may_hear?(person)
      return false if excluding.any? { |other| person.block_between?(other) }

      user = person.user
      user.present? && readable_by?(user)
    end

    # Checks only this record: the comment scope would inspect every discussion on the site.
    def readable_by?(user)
      return BetterTogether::CommentPolicy.new(user, record).show? if record.is_a?(BetterTogether::Comment)

      Pundit.policy_scope!(user, BetterTogether::Post.where(id: record.id)).exists?
    end
  end
end
