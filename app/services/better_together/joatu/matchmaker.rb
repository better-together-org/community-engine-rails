# frozen_string_literal: true

module BetterTogether
  module Joatu
    # Matchmaker finds offers or requests that align with a given record
    class Matchmaker
      # Returns the opposite type matches for a request or offer
      # - If given a Request -> returns matching Offers
      # - If given an Offer   -> returns matching Requests
      # Candidates are restricted to the same platform as record - mutual aid
      # matching does not cross tenant boundaries.
      # This is pair finding only. Use visible_matches or visible_to? before showing or
      # sending a result to anyone. Membership requests are never matched.
      def self.match(record)
        return BetterTogether::Joatu::Offer.none if record.is_a?(BetterTogether::Joatu::MembershipRequest)

        candidate_pairs(record)
      end

      # rubocop:todo Metrics/MethodLength
      # rubocop:todo-next Metrics/CyclomaticComplexity
      def self.candidate_pairs(record) # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
        offer_klass   = BetterTogether::Joatu::Offer
        request_klass = BetterTogether::Joatu::Request
        rl_klass      = BetterTogether::Joatu::ResponseLink

        case record
        when request_klass
          candidates = offer_klass.status_open.where(platform_id: record.platform_id)
          # Category overlap if any
          if record.category_ids.any?
            candidates = candidates.joins(:categories)
                                   .where(BetterTogether::Joatu::Category.table_name => { id: record.category_ids })
          end

          # Target type must align when present; target_id supports wildcard semantics
          candidates = candidates.where(target_type: record.target_type) if record.target_type.present?
          if record.target_id.present?
            candidates = candidates.where(
              "#{offer_klass.table_name}.target_id = ? OR #{offer_klass.table_name}.target_id IS NULL",
              record.target_id
            )
          end

          # Exclude same creator
          candidates = candidates.where.not(creator_id: record.creator_id)

          # Pair-specific ResponseLink exclusion (exclude if Request -> Offer link already exists for this pair)
          join_sql = ActiveRecord::Base.send(
            :sanitize_sql_array,
            [
              # rubocop:todo-next Layout/LineLength
              "LEFT JOIN #{rl_klass.table_name} AS rl ON rl.source_type = ? AND rl.source_id = ? AND rl.response_type = ? AND rl.response_id = #{offer_klass.table_name}.id",
              request_klass.name, record.id, offer_klass.name
            ]
          )
          candidates = candidates.joins(join_sql).where('rl.id IS NULL')

          exclude_block_related(candidates, record).distinct
        when offer_klass
          candidates = request_klass.status_open.where(platform_id: record.platform_id)
                                    .where.not(type: BetterTogether::Joatu::MembershipRequest.name)
          if record.category_ids.any?
            candidates = candidates.joins(:categories)
                                   .where(BetterTogether::Joatu::Category.table_name => { id: record.category_ids })
          end

          candidates = candidates.where(target_type: record.target_type) if record.target_type.present?
          if record.target_id.present?
            candidates = candidates.where(
              "#{request_klass.table_name}.target_id = ? OR #{request_klass.table_name}.target_id IS NULL",
              record.target_id
            )
          end

          candidates = candidates.where.not(creator_id: record.creator_id)

          # Pair-specific ResponseLink exclusion (exclude if Offer -> Request link already exists for this pair)
          join_sql = ActiveRecord::Base.send(
            :sanitize_sql_array,
            [
              # rubocop:todo-next Layout/LineLength
              "LEFT JOIN #{rl_klass.table_name} AS rl ON rl.source_type = ? AND rl.source_id = ? AND rl.response_type = ? AND rl.response_id = #{request_klass.table_name}.id",
              offer_klass.name, record.id, request_klass.name
            ]
          )
          candidates = candidates.joins(join_sql).where('rl.id IS NULL')

          exclude_block_related(candidates, record).distinct
        else
          raise ArgumentError, "Unsupported record type: #{record.class.name}"
        end
      end
      # rubocop:todo Metrics/AbcSize
      # rubocop:enable Metrics/MethodLength

      # Matches of the record that this user could open themselves.
      def self.visible_matches(record, user)
        # Blocks between the viewer and a match count too, whatever role the viewer holds.
        matches = match(record).where.not(creator_id: Array(user&.person&.block_related_person_ids))

        Current.set(platform: record.platform) do
          next matches.where(id: visible_offer_ids(user)) if record.is_a?(BetterTogether::Joatu::Request)

          matches.where(id: visible_request_ids(user))
                 .or(matches.where(id: visible_connection_request_ids(record.platform, user)))
        end
      end
      # rubocop:enable Metrics/AbcSize

      # Whether the user (nil for a guest) could open the offer or request.
      def self.visible_to?(record, user)
        return false if user&.person&.block_between?(record.creator)

        # Another person's access is judged without the acting agent credential's community limit.
        Current.set(platform: record.platform, credential_community: nil) { policy_class(record).new(user, record).show? }
      end

      def self.policy_class(record)
        case record
        when BetterTogether::Joatu::Offer then BetterTogether::Joatu::OfferPolicy
        when BetterTogether::Joatu::ConnectionRequest then BetterTogether::Joatu::ConnectionRequestPolicy
        else BetterTogether::Joatu::RequestPolicy
        end
      end

      def self.visible_offer_ids(user)
        BetterTogether::Joatu::OfferPolicy::Scope.new(user, BetterTogether::Joatu::Offer).resolve.select(:id)
      end

      # Connection requests are left to visible_connection_request_ids, which follows show?.
      def self.visible_request_ids(user)
        BetterTogether::Joatu::RequestPolicy::Scope.new(user, BetterTogether::Joatu::Request).resolve
                                                   .where.not(type: BetterTogether::Joatu::ConnectionRequest.name)
                                                   .select(:id)
      end

      # The request scope leaves out connection requests: network managers and owners may open them.
      def self.visible_connection_request_ids(platform, user)
        requests = BetterTogether::Joatu::ConnectionRequest.where(platform_id: platform.id)
        return requests.none.select(:id) unless user

        manager = user.permitted_to?('manage_network_connections', platform)
        (manager ? requests : requests.where(creator_id: user.person&.id)).select(:id)
      end

      private_class_method :candidate_pairs, :policy_class, :visible_offer_ids, :visible_request_ids, :visible_connection_request_ids

      # Counterparts created by someone who blocked, or was blocked by, the record's creator.
      def self.exclude_block_related(candidates, record)
        blocked_ids = record.creator&.block_related_person_ids
        blocked_ids.blank? ? candidates : candidates.where.not(creator_id: blocked_ids)
      end
    end
  end
end
