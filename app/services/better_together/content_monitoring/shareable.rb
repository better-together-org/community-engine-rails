# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # Whether others can already read a record, so that it may go to another organisation with its writer's
    # consent. Anything not listed stays: messages, profiles, communities, uploads, broadcasts, and pages and
    # events, which people other than their creator may edit.
    module Shareable
      # `scheduled` asks whether it will be shared once its publication time arrives.
      def self.shared?(record, scheduled: false)
        return false if record.try(:held?)
        return shared_reply?(record, scheduled:) if record.is_a?(BetterTogether::Comment)

        listed?(record) && shown_to_others?(record, scheduled:)
      end

      def self.shared_reply?(comment, scheduled:)
        !comment.hidden? && shared?(comment.commentable, scheduled:)
      end

      def self.listed?(record)
        case record
        when BetterTogether::Post then only_their_own?(record)
        when BetterTogether::Joatu::Offer, BetterTogether::Joatu::Request then open_to_browse?(record)
        else false
        end
      end

      # When a record that will be shared is published, if that is still to come.
      def self.due_at(record)
        published = record.is_a?(BetterTogether::Comment) ? record.commentable : record
        time = published.try(:published_at)
        time if time&.future?
      end

      # Nothing private, unpublished or belonging to a private community.
      def self.shown_to_others?(record, scheduled:)
        %w[public community].include?(record.privacy) && open_community?(record) && out?(record, scheduled:)
      end

      def self.open_community?(record)
        community = record.try(:community) || record.platform&.community
        community&.privacy != 'private'
      end

      def self.out?(record, scheduled:)
        !record.respond_to?(:published?) || record.published? || (scheduled && due_at(record).present?)
      end

      # A post others are credited on may hold their words.
      def self.only_their_own?(post)
        post.contributions.where.not(author_type: 'BetterTogether::Person', author_id: post.creator_id).none?
      end

      # Responses and membership or connection requests are seen by the people involved only.
      def self.open_to_browse?(record)
        !record.is_a?(BetterTogether::Joatu::MembershipRequest) &&
          !record.is_a?(BetterTogether::Joatu::ConnectionRequest) && !record.response_links_as_response.exists?
      end
    end
  end
end
