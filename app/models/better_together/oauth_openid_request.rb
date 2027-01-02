# frozen_string_literal: true

module BetterTogether
  # The nonce of one authorization code, copied into the ID token it is exchanged for.
  class OauthOpenidRequest < ApplicationRecord
    include ::Doorkeeper::OpenidConnect::Orm::ActiveRecord::Mixins::OpenidRequest

    self.table_name = 'better_together_oauth_openid_requests'
  end
end
