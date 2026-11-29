# frozen_string_literal: true

require 'rails_helper'

# The readiness checklist warns, without blocking, when tax rates exist but no tax registration does.
# Screenshot: spec/docs_screenshots/better_together/billing_readiness_tax_registration_spec.rb.
RSpec.describe 'Billing readiness tax registration warning DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  include_context 'with orders fixtures'
  include_context 'with builtin billing processors'
  include_context 'with billing switched on'

  let(:locale) { I18n.default_locale }

  before { clear_tax_setup }

  after { clear_tax_setup }

  def clear_tax_setup
    [host_platform.billing_tax_registrations, host_platform.billing_tax_rates, host_platform.billing_tax_zones].each(&:destroy_all)
  end

  it 'shows the warning with a link to the tax registrations screen', :aggregate_failures do
    create(:better_together_billing_tax_rate, platform: host_platform)

    get "/#{locale}/billing/agreement_requirements"

    expect(response.body).to include('id="billing-readiness-tax_registration"', 'id="billing-readiness-tax_registration-link"')
    expect(response.body).to include("/#{locale}/billing/tax_registrations")
  end

  it 'shows no link once a registration exists', :aggregate_failures do
    create(:better_together_billing_tax_rate, platform: host_platform)
    create(:better_together_billing_tax_registration, platform: host_platform)

    get "/#{locale}/billing/agreement_requirements"

    expect(response.body).to include('id="billing-readiness-tax_registration"')
    expect(response.body).not_to include('billing-readiness-tax_registration-link')
  end
end
