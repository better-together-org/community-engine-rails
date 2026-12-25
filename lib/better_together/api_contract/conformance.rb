# frozen_string_literal: true

require 'better_together/api_contract'

module BetterTogether
  module ApiContract
    # Every request spec response is checked against the committed OpenAPI document, for documented operations.
    # An undeclared field or status fails the example that produced it.
    # Use with: config.include BetterTogether::ApiContract::Conformance, type: :request
    module Conformance
      class Mismatch < StandardError; end

      # Operation keys that at least one response was checked against, written out per process.
      EXERCISED = Set.new
      # CI merges every shard's files into one directory, and process ids repeat across runners.
      RUN_TOKEN = SecureRandom.hex(8)

      def self.definition
        # openapi_first is a test dependency, so eager loading this file must not need it.
        require 'openapi_first'
        @definition ||= OpenapiFirst.load(document_path)
      end

      # The path is the one the spec asked for: an authentication failure rewrites PATH_INFO on the request.
      def self.check!(verb, path, request, response)
        env = rack_env(verb, path, request)
        result = definition.validate_response(Rack::Request.new(env), response)
        return unless result

        raise Mismatch, "#{verb.upcase} #{env['PATH_INFO']}: #{result.error.message}" unless result.valid?

        # Only a success counts as checked: a refusal never compares the success schema.
        record("#{verb} #{env['PATH_INFO']}") if (200..299).cover?(response.status)
      end

      # Appended as they happen (parallel workers skip suite hooks); bin/ci-api-contract-exercised reads them all.
      def self.record(key)
        return unless EXERCISED.add?(key)

        dir = BetterTogether::ApiContract.output_root.join('tmp/api_contract')
        FileUtils.mkdir_p(dir)
        File.write(dir.join("exercised-#{RUN_TOKEN}.txt"), "#{key}\n", mode: 'a')
      end

      # The validator skips a request whose content type is not the documented one, so send that one.
      def self.rack_env(verb, path, request)
        path = URI::DEFAULT_PARSER.parse(path).path
        env = request.env.merge('REQUEST_METHOD' => verb.to_s.upcase, 'SCRIPT_NAME' => '', 'PATH_INFO' => path)
        content_type = documented_content_type(verb.to_s, path)
        content_type ? env.merge('CONTENT_TYPE' => content_type) : env
      end

      def self.documented_content_type(verb, path)
        item = paths.find { |pattern, operations| operations.key?(verb) && pattern.match?(path) }&.last
        return unless item

        item.dig(verb, 'requestBody', 'content').to_h.keys.first
      end

      # Literal paths first, so /people/me is not taken for /people/{id}.
      def self.paths
        @paths ||= YAML.safe_load_file(document_path).fetch('paths').sort_by { |path, _| path.count('{') }.map do |path, item|
          [/\A#{Regexp.escape(path).gsub(/\\\{\w+\\\}/, '[^\/]+')}\z/, item]
        end
      end

      def self.document_path
        BetterTogether::ApiContract.document_path.to_s
      end

      %i[get post put patch delete].each do |verb|
        define_method(verb) do |path, **args|
          super(path, **args).tap do
            Conformance.check!(verb, path, request, response) unless RSpec.current_example.metadata[:skip_api_contract]
          end
        end
      end
    end
  end
end
