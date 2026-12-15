# frozen_string_literal: true

module BetterTogether
  # Removes platforms the new-platform wizard created and nobody finished: still on the placeholder
  # host, never given a steward, older than the retention window. Anything with a person on it, a real
  # domain or a non-placeholder name is left alone. Run with dry_run: true to list candidates only.
  class NewPlatformDraftCleanupJob < ApplicationJob
    queue_as :default

    RETENTION = 14.days
    PLACEHOLDER_HOST = '.pending.invalid'

    def self.candidates(older_than: RETENTION)
      HostedPlatform
        .where(host: false, protected: false)
        .where(created_at: ...older_than.ago)
        .select { |platform| abandoned?(platform) }
    end

    def self.abandoned?(platform)
      platform.host_url.to_s.end_with?(PLACEHOLDER_HOST) &&
        platform.person_platform_memberships.none? &&
        platform.name.to_s.start_with?(NewPlatformSetupController::PLACEHOLDER_PREFIX)
    end

    def perform(dry_run: false, older_than: RETENTION)
      found = self.class.candidates(older_than:)
      return found.map(&:identifier) if dry_run

      found.map do |platform|
        remove(platform)
        platform.identifier
      end
    end

    private

    def remove(platform)
      community = platform.community
      ActiveRecord::Base.transaction do
        platform.destroy!
        destroy_placeholder_community(community)
      end
      Rails.logger.info("[NewPlatformDraftCleanupJob] removed abandoned draft #{platform.identifier}")
    end

    def destroy_placeholder_community(community)
      return unless community && community.name.to_s.start_with?(NewPlatformSetupController::PLACEHOLDER_PREFIX)
      return if community.person_community_memberships.any?

      community.destroy!
    end
  end
end
