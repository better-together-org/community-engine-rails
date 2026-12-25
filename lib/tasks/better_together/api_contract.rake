# frozen_string_literal: true

# Run with RAILS_ENV=test so field types come from a current schema.
require 'better_together/api_contract'
namespace :better_together do
  namespace :api do
    desc 'Generate swagger/v1/swagger.yaml from routes, resources and config/api_contract'
    task docs: :environment do
      BetterTogether::ApiContract::Document.new.write
      puts "Wrote #{BetterTogether::ApiContract::DOCUMENT_PATH}."
    end

    desc 'Fail when the committed OpenAPI document is out of date'
    task check: :environment do
      abort 'Stale API document, run better_together:api:docs' if BetterTogether::ApiContract::Document.new.stale?

      puts 'API document is current.'
    end

    desc 'Fail when a routed operation is missing from the contract'
    task verify: :environment do
      problems = BetterTogether::ApiContract::Check.new.problems
      abort problems.join("\n") if problems.any?

      puts 'API contract covers every routed operation.'
    end
  end
end
