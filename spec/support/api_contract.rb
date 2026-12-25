# frozen_string_literal: true

require 'better_together/api_contract/conformance'

RSpec.configure do |config|
  config.include BetterTogether::ApiContract::Conformance, type: :request
end
