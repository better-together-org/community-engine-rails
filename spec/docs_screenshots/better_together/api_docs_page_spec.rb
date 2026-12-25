# frozen_string_literal: true

# Capture command (run from repo root):
#   RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec spec/docs_screenshots/better_together/api_docs_page_spec.rb

require 'rails_helper'

# The expectations run inside the capture block.
# rubocop:disable-next RSpec/NoExpectationExample
RSpec.describe 'Documentation screenshots for the API reference page', :docs_screenshot, :js, :no_auth, retry: 0,
                                                                                                        type: :feature do
  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'
  end

  # Each state is captured twice: annotated, and plain for reuse without callouts.
  def capture(name, title:, step:, callouts:, note: 'Every operation is a button reachable from the keyboard.', &)
    [[name, callouts], ["#{name}_plain", []]].each do |file, shown|
      BetterTogether::CapybaraScreenshotEngine.capture(
        file, device: :both, metadata: metadata_for(file), callouts: shown.map { |callout| callout.except(:description) },
              narrative: narrative_for(title, step, shown, note), &
      )
    end
  end

  def metadata_for(flow)
    { locale: I18n.default_locale, role: 'visitor', feature_set: 'api_docs', flow:,
      source_spec: self.class.metadata[:file_path] }
  end

  def narrative_for(title, step, callouts, note)
    { title:, audience: %w[developer], journey_step: step,
      callouts: callouts.map { |callout| callout.slice(:id, :title, :description) },
      accessibility_notes: note }
  end

  it 'captures the reference as a visitor sees it' do
    capture('api_docs_page', title: 'API reference', step: 'I read the API reference without an account.',
                             callouts: [{ id: 'heading', selector: '.api-docs-header', title: 'Public reference',
                                          description: 'No sign-in is needed to read it.', bullets: [] }]) do
      visit '/api/docs'
      expect(page).to have_css('#swagger-ui .opblock', wait: 15)
    end
  end

  it 'captures a call made against this platform' do
    capture('api_docs_try_it_out', title: 'Try a call', step: 'I send a request to the platform I am reading.',
                                   callouts: [{ id: 'request_url', selector: '#operations-Authentication-post_api_auth_sign_in .request-url',
                                                title: 'Sign in from the page',
                                                description: 'The call goes to this platform.', bullets: [] }]) do
      visit '/api/docs'
      find('#operations-Authentication-post_api_auth_sign_in', wait: 15).click
      within('#operations-Authentication-post_api_auth_sign_in') do
        click_button 'Try it out'
        click_button 'Execute'
        expect(page).to have_css('.request-url', wait: 15)
      end
      page.scroll_to(find('.request-url'), align: :center)
    end
  end

  it 'captures the message shown when the document cannot be loaded' do
    allow(BetterTogether).to receive(:swagger_additional_endpoints).and_return([['/missing.yaml', 'Missing']])

    capture('api_docs_load_error', title: 'Document unavailable', step: 'I am told what went wrong.',
                                   callouts: [{ id: 'load_error', selector: '#api-docs-load-error',
                                                title: 'Load error', description: 'A link to the document is offered.',
                                                bullets: [] }]) do
      visit '/api/docs?definition=1'
      expect(page).to have_css('#api-docs-load-error', visible: :visible, wait: 15)
    end
  end

  it 'captures the MCP tool reference' do
    capture('api_docs_mcp_tools', title: 'Tools for AI assistants',
                                  note: 'Each tool is a headed section; wide argument tables scroll by keyboard.',
                                  step: 'I see which tools an assistant can use and what each one needs.',
                                  callouts: [{ id: 'first_tool', selector: '.api-docs-tool .api-docs-tier',
                                               title: 'Access tier', description: 'Says whether sign-in is needed.',
                                               bullets: [] }]) do
      visit '/api/docs/mcp'
      expect(page).to have_css('.api-docs-tool', wait: 15)
    end
  end
end
