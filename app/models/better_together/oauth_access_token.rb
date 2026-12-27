# frozen_string_literal: true

module BetterTogether
  # OAuth2 access token for API and MCP authentication.
  # Issued by Doorkeeper, validated on each API/MCP request.
  class OauthAccessToken < PlatformRecord
    include ::Doorkeeper::Orm::ActiveRecord::Mixins::AccessToken

    self.table_name = 'better_together_oauth_access_tokens'

    # Both describe a person's sign-in; a client_credentials request would otherwise set them itself.
    before_create { self.auth_time = self.sign_in_methods = nil if resource_owner_id.blank? }
  end
end
