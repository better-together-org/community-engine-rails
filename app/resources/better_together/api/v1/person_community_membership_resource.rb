# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # Serializes the PersonCommunityMembership class
      class PersonCommunityMembershipResource < ::BetterTogether::Api::ApplicationResource
        model_name '::BetterTogether::PersonCommunityMembership'

        # Attributes
        attribute :status

        # Relationships
        has_one :member, class_name: 'Person'
        has_one :joinable, class_name: 'Community', foreign_key: :joinable_id
        has_one :role

        # Runs after the Pundit create check: the actor may only add a person they could pick.
        before_save :require_assignable_member, if: -> { @model.new_record? }

        def require_assignable_member
          people = BetterTogether::PersonPolicy::AssignableScope.new(context[:current_user], BetterTogether::Person)
          return if people.resolve.exists?(id: @model.member_id)

          raise Pundit::NotAuthorizedError, query: :create?, record: @model
        end

        # Filters
        filter :status
        filter :member_id
        filter :joinable_id

        # Platform managers read the memberships of the platform being served. Everyone else reads what
        # the membership policy allows: their own, and those of the communities they manage.
        def self.readable_memberships(user, person)
          memberships = BetterTogether::PersonCommunityMembership
          return memberships.where(joinable_id: platform_community_ids) if person&.platform_manager?

          BetterTogether::PersonCommunityMembershipPolicy::Scope.new(user, memberships.all).resolve
        end

        def self.platform_community_ids
          BetterTogether::Community.where(platform_id: Current.platform&.id).select(:id)
        end

        def self.records(options = {}) # rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/MethodLength, Metrics/PerceivedComplexity
          context = options[:context]
          user = context[:current_user]
          person = context[:current_person]
          context[:policy_used]&.call

          return BetterTogether::PersonCommunityMembership.none unless user.present?

          scope = readable_memberships(user, person)

          # Scope by community_id if nested under communities
          scope = scope.where(joinable_id: context[:community_id]) if context[:community_id].present?

          # Scope by person_id if nested under people
          if context[:person_id].present?
            return scope.none unless context[:person_id] == person&.id.to_s || person&.platform_manager?

            scope = scope.where(member_id: context[:person_id])
          end

          scope
        end # rubocop:enable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/MethodLength, Metrics/PerceivedComplexity
      end
    end
  end
end
