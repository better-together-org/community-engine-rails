# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the public API reference page; docs.js, feature specs and screenshots target these.
RSpec.describe 'API documentation DOM contract', :no_auth, type: :request do # rubocop:disable RSpec/DescribeClass
  it 'renders the landmarks, mount point and messages', :aggregate_failures do
    get '/api/docs'
    page = Nokogiri::HTML(response.body)

    expect(page.at_css('a.api-docs-skip-link')['href']).to eq('#api-docs-main')
    expect(page.at_css('main#api-docs-main h1#api-docs-heading')).to be_present
    expect(page.at_css('#swagger-ui')['data-document-url']).to eq('/api/docs/v1/swagger.yaml')
    expect(page.at_css('#api-docs-load-error')['role']).to eq('alert')
    expect(page.at_css('#api-docs-load-error')['hidden']).not_to be_nil
    expect(page.at_css('#api-docs-definitions')).to be_nil
  end
end
