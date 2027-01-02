# frozen_string_literal: true

require 'rails_helper'

# Reaching the API reference by clicking, and getting back.
RSpec.describe 'API documentation navigation', :js, :no_auth, retry: 0 do
  let(:password) { 'SecureTest123!@#' }

  def expect_docs_then_return
    expect(page).to have_css('#swagger-ui .opblock', minimum: 1, wait: 20)
    click_link 'api-docs-platform-link'
    expect(page).to have_current_path(%r{\A/en/?\z}, wait: 20)
  end

  it 'reaches the reference from Settings > Developer' do
    user = create(:better_together_user, :confirmed, password:)
    capybara_sign_in_user(user.email, password)
    expect(page).to have_no_field('user[password]', wait: 10)
    visit '/en'
    find('#user-nav [data-bs-toggle="dropdown"]', match: :first).click
    find('a[data-identifier="settings"]').click
    find('#developer-tab', wait: 10).click
    click_link 'developer-api-docs-link'

    expect_docs_then_return
  end

  it 'reaches the reference from the host OAuth applications page', :as_platform_manager do
    capybara_login_as_platform_steward
    expect(page).to have_no_field('user[password]', wait: 10)
    visit '/en/host/oauth_applications'
    click_link 'oauth-apps-api-docs-link'

    expect_docs_then_return
  end

  context 'with a 360px wide screen' do
    after { page.driver.browser.execute_cdp('Emulation.clearDeviceMetricsOverride') }

    it 'does not scroll sideways' do
      page.driver.browser.execute_cdp('Emulation.setDeviceMetricsOverride',
                                      width: 360, height: 780, deviceScaleFactor: 1, mobile: false)
      visit '/api/docs'
      expect(page).to have_css('.json-schema-2020-12-accordion', minimum: 1, wait: 20)

      overflow = page.evaluate_script('document.documentElement.scrollWidth - document.documentElement.clientWidth')
      expect(overflow).to be <= 0
    end
  end
end
