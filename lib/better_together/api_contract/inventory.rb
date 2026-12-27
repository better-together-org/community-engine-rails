# frozen_string_literal: true

module BetterTogether
  module ApiContract
    # The machine-facing operations, read from the engine's route table so the list cannot go stale.
    class Inventory
      Operation = Struct.new(:verb, :path, :controller, :action, :relationship, :source, keyword_init: true) do
        def key
          ApiContract.key(verb, path)
        end
      end

      # HTML screens and the documentation page itself are not part of the API.
      API_PATH = %r{\A/(api|inbound-email)/|/federation/|\A/(:locale/)?metrics/}
      NOT_API = %r{\A/api/docs(/|\z)|/host/}

      def self.default_route_sets
        sets = [BetterTogether::Engine.routes]
        sets << Rails.application.routes if ApiContract.host_root
        sets
      end

      def initialize(route_sets = self.class.default_route_sets)
        @route_sets = route_sets
      end

      def operations
        @operations ||= routes.filter_map { |route| operation(route) }
                              .uniq(&:key)
                              .reject { |op| put_alias?(op) }
                              .sort_by { |op| [op.path, op.verb] }
      end

      private

      def routes
        @routes ||= @route_sets.flat_map { |set| set.routes.to_a }
      end

      def operation(route)
        controller = route.defaults[:controller]
        path = route.path.spec.to_s.sub('(.:format)', '')
        return unless controller && path.match?(API_PATH) && !path.match?(NOT_API)

        Operation.new(verb: verb_of(route), path: template(path), controller:, **route.defaults.slice(:action, :relationship, :source))
      end

      # Relationship updates are routed as PUT|PATCH; PATCH is the documented verb.
      def verb_of(route)
        route.verb.to_s.downcase.split('|').last
      end

      def template(path)
        path.gsub(/:(\w+)/) { "{#{Regexp.last_match(1)}}" }
      end

      # Rails routes both PUT and PATCH to update; PATCH is the documented one.
      def put_alias?(operation)
        operation.verb == 'put' && patch_paths.include?([operation.path, operation.action])
      end

      def patch_paths
        @patch_paths ||= routes.filter_map do |route|
          next unless route.verb.to_s == 'PATCH'

          [template(route.path.spec.to_s.sub('(.:format)', '')), route.defaults[:action]]
        end.to_set
      end
    end
  end
end
