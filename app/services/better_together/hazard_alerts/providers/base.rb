# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    module Providers
      # Contract for alert providers. A provider reads its service and returns
      # normalized data; it never touches the database. Every provider must pass the
      # "a hazard alert provider" shared examples.
      class Base
        class Error < StandardError; end

        attr_reader :config

        def initialize(config = {})
          @config = (config || {}).with_indifferent_access
        end

        # @return [Result] the alerts the service currently reports for the scope
        def fetch(_scope)
          raise NotImplementedError, "#{self.class} must implement #fetch"
        end

        # nil, or why this provider cannot use its config. Checked when a source is saved.
        def config_error; end

        # @return [LevelScheme]
        def level_scheme
          raise NotImplementedError, "#{self.class} must implement #level_scheme"
        end

        # Human name of the feed this config reads, for stewards.
        def display_name; end

        # Credit line and links a page shows next to this provider's alerts.
        def attribution; end
        def licence_url; end
        def official_url(_locale = I18n.locale); end
      end
    end
  end
end
