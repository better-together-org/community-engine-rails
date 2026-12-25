# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # Whether others can already read a record, so that it may go to another organisation with its writer's
    # consent. Anything not listed stays: messages, profiles, communities, uploads, broadcasts, and pages and
    # events, which people other than their creator may edit.
    module Shareable
      def self.shared?(record)
        case record
        when BetterTogether::Comment then !record.hidden? && shared?(record.commentable)
        when BetterTogether::Post, BetterTogether::Joatu::Offer, BetterTogether::Joatu::Request
          shown_to_others?(record)
        else false
        end
      end

      # Nothing private, unpublished or belonging to a private community.
      def self.shown_to_others?(record)
        community = record.try(:community) || record.platform&.community
        %w[public community].include?(record.privacy) && community&.privacy != 'private' &&
          (!record.respond_to?(:published?) || record.published?)
      end
    end
  end
end
