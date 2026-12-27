# frozen_string_literal: true

module BetterTogether
  # A platform's managers ask for and stop second-factor resets on that platform. The person concerned may stop
  # their own. Who can be reset is decided by the model.
  class MfaResetRequestPolicy < ApplicationPolicy
    def index?
      manages_platform?
    end

    def create?
      manages_platform?
    end

    def cancel?
      manages_platform? || (agent.present? && record.subject == agent)
    end

    private

    def manages_platform?
      platform = record.respond_to?(:platform) ? record.platform : nil
      agent.present? && platform.present? && agent.permitted_to?('manage_platform', platform)
    end
  end
end
