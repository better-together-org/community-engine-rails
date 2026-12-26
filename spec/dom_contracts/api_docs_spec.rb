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
    expect(page.at_css('#swagger-ui')['data-oauth-redirect']).to eq('/api/docs/assets/oauth2-redirect.html')
    expect(page.at_css('#api-docs-load-error')['role']).to eq('alert')
    expect(page.at_css('#api-docs-load-error')['hidden']).not_to be_nil
    expect(page.at_css('#api-docs-definitions')).to be_nil
  end

  it 'renders one section per MCP tool with stable ids', :aggregate_failures do
    get '/api/docs/mcp'
    page = Nokogiri::HTML(response.body)
    tools = BetterTogether::Api::McpToolCatalog.new.tools

    expect(page.at_css('a.api-docs-skip-link')['href']).to eq('#api-docs-main')
    expect(page.at_css('main#api-docs-main h1#api-docs-mcp-heading')).to be_present
    expect(page.css('#api-docs-mcp-tools .api-docs-tool').map { |section| section['id'] })
      .to eq(tools.map { |tool| "mcp-tool-#{tool.name}" })
    expect(page.at_css('a#api-docs-rest-link')['href']).to start_with('/api/docs?')
  end

  it 'hides the MCP reference when the platform has MCP turned off', :aggregate_failures do
    allow(Rails.application.config.mcp).to receive(:enabled).and_return(false)

    get '/api/docs'
    expect(Nokogiri::HTML(response.body).at_css('a#api-docs-mcp-link')).to be_nil
    get '/api/docs/mcp'
    expect(response).to have_http_status(:not_found)
  end

  it 'links to the MCP reference from the API reference' do
    get '/api/docs'

    expect(Nokogiri::HTML(response.body).at_css('a#api-docs-mcp-link')['href']).to start_with('/api/docs/mcp?')
  end
end
