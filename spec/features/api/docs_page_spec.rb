# frozen_string_literal: true

require 'rails_helper'

# The API reference in a real browser.
# Criteria: docs/implementation/current_plans/api_contract_acceptance_criteria.md
RSpec.describe 'API documentation page', :accessibility, :js, :no_auth, retry: 0 do
  it 'DOC-1 renders the reference for a visitor' do
    visit '/api/docs'

    expect(page).to have_css('#swagger-ui .info', wait: 15)
    expect(page).to have_css('#swagger-ui .opblock', minimum: 1)
    expect(page).to have_no_css('#api-docs-load-error', visible: :visible)
  end

  it 'DOC-2 sends "Try it out" to this platform' do
    visit '/api/docs'
    find('#operations-Authentication-post_api_auth_sign_in', wait: 15).click
    within('#operations-Authentication-post_api_auth_sign_in') do
      click_button 'Try it out'
      click_button 'Execute'
    end

    expect(page).to have_css('.request-url', text: %r{http://[^/]+/api/auth/sign-in\b}, wait: 15)
  end

  it 'AL-1 passes axe on the whole page' do
    visit '/api/docs'
    expect(page).to have_css('#swagger-ui .opblock', wait: 15)

    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  it 'AL-1 passes axe with an operation open' do
    visit '/api/docs'
    find('#operations-Authentication-post_api_auth_sign_in', wait: 15).click
    expect(page).to have_css('.opblock.is-open .responses-table')

    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  it 'explains a document that cannot be loaded' do
    allow(BetterTogether).to receive(:swagger_additional_endpoints).and_return([['/missing.yaml', 'Missing']])

    visit '/api/docs?definition=1'

    expect(page).to have_css('#api-docs-load-error', visible: :visible, wait: 15)
  end

  it 'DOC-5 lists the MCP tools with their tier and arguments' do
    visit '/api/docs'
    click_link 'Tools for AI assistants (MCP)'

    expect(page).to have_css('.api-docs-tool', minimum: 20)
    within('#mcp-tool-BetterTogetherMcpCreatePostTool') do
      expect(page).to have_text('Sign-in needed')
      expect(page).to have_css('tbody th', text: 'title')
    end
  end

  it 'AL-1 passes axe on the MCP reference' do
    visit '/api/docs/mcp'
    expect(page).to have_css('.api-docs-tool', minimum: 20)

    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end
end
