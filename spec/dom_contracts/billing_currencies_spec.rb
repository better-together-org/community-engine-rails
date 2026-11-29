# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the currency settings: the stable identifiers that documentation screenshots
# (spec/docs_screenshots/better_together/billing_currencies_spec.rb) and downstream tooling target.
RSpec.describe 'Billing currencies DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  include_context 'with clean billing processors'
  include_context 'with builtin billing processors'
  include_context 'with billing switched on'

  let(:locale) { I18n.default_locale }

  def expect_ids(*ids)
    ids.each { |id| expect(response.body).to include(%(id="#{id}")), "expected id=#{id.inspect} in the page" }
  end

  it 'exposes the summary and its edit link on the payment methods page' do
    get "/#{locale}/billing/processor_settings"

    expect_ids('billing-currencies-summary', 'billing-currencies-summary-text', 'billing-currencies-edit-link')
  end

  it 'exposes the form identifiers' do
    get "/#{locale}/billing/currencies/edit"

    expect(response).to have_http_status(:ok)
    expect_ids('billing-currencies-page', 'billing-currencies-form', 'billing-currencies-enabled', 'billing-currencies-primary',
               'billing-currencies-save-btn', 'billing-currencies-cancel-link', 'billing-currencies-back-link')
  end

  it 'exposes the error list when a choice is refused' do
    patch "/#{locale}/billing/currencies", params: { enabled: %w[CAD], primary: 'USD' }

    expect(response).to have_http_status(:unprocessable_content)
    expect_ids('billing-currencies-errors')
  end
end
