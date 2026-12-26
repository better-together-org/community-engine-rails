# frozen_string_literal: true

require 'rails_helper'

# A route may only be left out as "always refused" if it is.
RSpec.describe 'Relationship writes left out of the API document', :as_user, :skip_api_contract, type: :request do
  let(:headers) { api_auth_headers(BetterTogether::User.find_by!(email: 'user@example.test')) }
  let(:operations) do
    BetterTogether::ApiContract::Config.new.excluded.keys.grep(%r{\A(post|put|patch|delete) .*/relationships/})
  end

  it 'refuses every one of them', :aggregate_failures do
    expect(operations).not_to be_empty

    operations.each do |operation|
      verb, path = operation.split
      send(verb, path.gsub(/\{[^}]+\}/, SecureRandom.uuid), params: { data: [] }.to_json, headers:)
      expect(response.status).to eq(403), "#{operation} answered #{response.status}"
      # The guard's own refusal, not a role check that a more privileged caller would pass.
      expect(response.body).to include('Relationships cannot be changed this way.'), operation
    end
  end
end
