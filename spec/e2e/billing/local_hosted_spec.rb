# frozen_string_literal: true

require 'rails_helper'

skip_reason = !BetterTogether::E2E::Target.current.local? && 'local only: needs a second platform'

# A platform that is not the host cannot sell until it has accepted the hosted billing agreements. Needs a second
# platform, so it runs on the local app.
RSpec.describe 'Billing e2e: a platform that is not the host', :js, :multi_host, :skip_host_setup, retry: 0, skip: skip_reason,
                                                                                                   type: :feature do
  include BetterTogether::CapybaraFeatureHelpers
  include BetterTogether::BillingJourneyHelpers

  include_context 'with clean billing processors'
  include_context 'with builtin billing processors'
  include_context 'with billing switched on'

  let!(:host_platform) { configure_host_platform }
  let!(:hosted) { create_platform_on_hostname('hosted.mds.localhost', name: 'Garden Club') }

  # A listed plan of its own, so there is something that must not be offered.
  let!(:hosted_plan) do
    create(:better_together_billing_plan, :unlinked, platform: hosted, processor: nil, name: 'Hosted only plan', listed: true,
                                                     amount_cents: 500, currency: 'CAD', accepted_payment_methods: %w[cash])
  end

  before { hosted.billing_processor_settings.destroy_all }

  it 'sells nothing until it has accepted the hosted agreements', :aggregate_failures, story: %w[safety] do
    visit multi_host_url('hosted.mds.localhost', billing_path('catalog'))

    expect(page).to have_no_text('Hosted only plan')
    expect(page).to have_no_css('[id^="buy_"]')
  end
end
