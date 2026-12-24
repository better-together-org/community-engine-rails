# frozen_string_literal: true

module BetterTogether
  # Run when a membership starts or ends by date so the member's cached roles and permissions are rebuilt.
  class ExpireMemberPermissionCacheJob < ApplicationJob
    queue_as :default

    def perform(member_id)
      BetterTogether::Person.find_by(id: member_id)&.expire_permission_cache!
    end
  end
end
