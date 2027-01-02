# frozen_string_literal: true

module BetterTogether
  module Api
    # Volumes, issues and articles name no community, so a credential limited to one community
    # can neither read them (the resource scope) nor create them (this).
    module PublicationCredentialLimit
      extend ActiveSupport::Concern

      included do
        before_action :refuse_community_limited_credential, only: :create
      end

      private

      def refuse_community_limited_credential
        head :forbidden if token_actor&.community
      end
    end
  end
end
