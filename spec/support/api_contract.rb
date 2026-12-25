# frozen_string_literal: true

require 'openapi_first'
require 'better_together/api_contract'

# Every request spec response is checked against the committed OpenAPI document, for documented
# operations. An undeclared field or status fails the example that produced it.
module ApiContractConformance
  class Mismatch < StandardError; end

  # Operation keys that at least one response was checked against, written out per process.
  EXERCISED = Set.new

  def self.definition
    @definition ||= OpenapiFirst.load(BetterTogether::Engine.root.join(BetterTogether::ApiContract::DOCUMENT_PATH).to_s)
  end

  # The path is the one the spec asked for: an authentication failure rewrites PATH_INFO on the request.
  def self.check!(verb, path, request, response)
    env = rack_env(verb, path, request)
    result = definition.validate_response(Rack::Request.new(env), response)
    return unless result

    record("#{verb} #{env['PATH_INFO']}")
    raise Mismatch, "#{verb.upcase} #{env['PATH_INFO']}: #{result.error.message}" unless result.valid?
  end

  # Appended as they happen (parallel workers skip suite hooks); bin/ci-api-contract-exercised reads them all.
  def self.record(key)
    return unless EXERCISED.add?(key)

    dir = BetterTogether::Engine.root.join('tmp/api_contract')
    FileUtils.mkdir_p(dir)
    File.write(dir.join("exercised-#{Process.pid}.txt"), "#{key}\n", mode: 'a')
  end

  def self.rack_env(verb, path, request)
    request.env.merge('REQUEST_METHOD' => verb.to_s.upcase, 'SCRIPT_NAME' => '',
                      'PATH_INFO' => URI::DEFAULT_PARSER.parse(path).path)
  end

  %i[get post put patch delete].each do |verb|
    define_method(verb) do |path, **args|
      super(path, **args).tap do
        ApiContractConformance.check!(verb, path, request, response) unless self.class.metadata[:skip_api_contract]
      end
    end
  end
end

RSpec.configure do |config|
  config.include ApiContractConformance, type: :request
end
