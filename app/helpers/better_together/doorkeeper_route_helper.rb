# frozen_string_literal: true

module BetterTogether
  # Doorkeeper's consent page calls oauth_authorization_path, but CE draws the route inside its `api` namespace.
  module DoorkeeperRouteHelper
    def oauth_authorization_path(*)
      better_together.api_oauth_authorization_path(*)
    end
  end
end
