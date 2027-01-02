# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # Allow-list of alert providers. Hosts register more inside config.to_prepare:
    # Registry.register('my_service', 'MyApp::MyServiceAlerts').
    module Registry
      BUILT_IN = {
        'environment_canada' => 'BetterTogether::HazardAlerts::Providers::EnvironmentCanada'
      }.freeze

      class UnknownProvider < StandardError; end

      class << self
        def register(key, class_name)
          extra[key.to_s] = class_name.to_s
        end

        def unregister(key)
          extra.delete(key.to_s)
        end

        def keys
          providers.keys
        end

        def registered?(key)
          providers.key?(key.to_s)
        end

        def build(key, config = {})
          class_name = providers.fetch(key.to_s) { raise UnknownProvider, "Unknown alert provider: #{key}" }
          class_name.constantize.new(config)
        end

        private

        def providers
          BUILT_IN.merge(extra)
        end

        def extra
          @extra ||= {}
        end
      end
    end
  end
end
