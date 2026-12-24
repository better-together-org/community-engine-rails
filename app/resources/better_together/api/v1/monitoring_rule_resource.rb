# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # A platform's watch list, for its safety reviewers.
      class MonitoringRuleResource < ::BetterTogether::Api::ApplicationResource
        model_name '::BetterTogether::MonitoringRule'

        attributes :kind, :value, :category, :severity, :active

        filters :kind, :severity

        before_create { _model.platform = Current.platform }
      end
    end
  end
end
