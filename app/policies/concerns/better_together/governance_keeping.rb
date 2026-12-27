# frozen_string_literal: true

module BetterTogether
  # Who keeps a governing body's records: whoever holds manage_governance on the body, or a platform steward when
  # the body is public.
  module GovernanceKeeping
    PERMISSION = 'manage_governance'

    private

    def keeps_records_of?(body)
      return false unless agent.present? && body.present?
      return false unless body.platform_id == current_platform&.id

      permitted_to?(PERMISSION, body) || (platform_manager? && privacy_public?(body))
    end

    # The bodies keeps_records_of? allows, for scopes.
    def kept_bodies
      ids = agent.person_community_memberships.current.includes(:joinable).map(&:joinable).uniq
                 .select { |body| agent.permitted_to?(PERMISSION, body) }.map(&:id)
      return ids unless platform_manager?

      BetterTogether::Community.where(id: ids)
                               .or(BetterTogether::Community.where(privacy: 'public').within_privacy_ceiling)
                               .select(:id)
    end
  end
end
