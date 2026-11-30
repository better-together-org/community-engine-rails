# frozen_string_literal: true

require 'rails_helper'

# rubocop:disable RSpec/NoExpectationExample
# Not run in normal CI (needs RUN_DOCS_SCREENSHOTS=1 and a browser):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec \
#     spec/docs_screenshots/better_together/billing_subscribers_events_journeys_spec.rb'
# Drives matrix rows E16, F2 and F3. The report screens (F4, F5) have their own shots in billing_tax_reports_spec.
RSpec.describe 'Documentation screenshots for billing subscribers and events', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper

  include_context 'with a fully configured billing platform'

  let(:term) { BetterTogether::Billing::SubscriptionTerm.order(:created_at).last }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    create(:better_together_billing_event, platform: host_platform, processing_status: 'dead_lettered', dead_lettered_at: 1.hour.ago,
                                           dead_letter_reason: 'retries_exhausted', last_attempted_at: 2.hours.ago)
    activate_subscription
  end

  after { Current.platform = nil }

  it 'captures the subscribers list and one subscriber' do
    capture_billing_shot('billing_journey_subscribers', target: '#billing-subscribers-table', title: 'Subscribers',
                                                        bullet: 'Everyone with a plan, and its state.', metadata: { role: :steward }) do
      sign_in_as(:steward)
      visit_billing('subscribers')
    end
    capture_billing_shot('billing_journey_subscriber', target: '#subscriber-waive-btn', title: 'One subscriber',
                                                       bullet: 'Waive, cancel or move to the current price.', metadata: { role: :steward }) do
      sign_in_as(:steward)
      visit_billing("subscribers/#{term.id}")
    end
  end

  it 'captures the event log' do
    capture_billing_shot('billing_journey_events', target: '#billing-events-table', title: 'Events needing attention',
                                                   bullet: 'Retry a dead-lettered event.', metadata: { role: :steward }) do
      sign_in_as(:steward)
      visit_billing('events')
    end
  end
end
# rubocop:enable RSpec/NoExpectationExample
