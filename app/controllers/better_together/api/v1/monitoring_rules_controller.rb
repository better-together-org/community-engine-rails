# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # JSON:API for the watch list. Reviewers manage it themselves, not through automated agents.
      class MonitoringRulesController < BetterTogether::Api::ApplicationController
        require_oauth_scopes :read, only: %i[index show]
        require_oauth_scopes :write, only: %i[create update destroy]

        before_action :refuse_agent_changes, only: %i[create update destroy]

        private

        def refuse_agent_changes
          render_agent_forbidden if agent_credential?
        end
      end
    end
  end
end
