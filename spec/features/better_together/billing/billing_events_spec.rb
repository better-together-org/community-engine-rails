# frozen_string_literal: true

require 'rails_helper'

# In a real browser, as the steward: a billing event that was dead-lettered shows up under problems, can be opened, and
# can be retried, which queues it again and says who asked. An event that went through offers no retry.
RSpec.describe 'Billing events', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper

  include_context 'with a fully configured billing platform'

  let!(:dead) do
    create(:better_together_billing_event, platform: host_platform, processing_status: 'dead_lettered', dead_lettered_at: 1.hour.ago,
                                           dead_letter_reason: 'retries_exhausted', last_attempted_at: 2.hours.ago)
  end
  let!(:done) { create(:better_together_billing_event, platform: host_platform, processing_status: 'processed') }

  before do
    Current.platform = host_platform
    sign_in_as(:steward)
  end

  after { Current.platform = nil }

  it 'finds a dead-lettered event, opens it and retries it (E16)', :aggregate_failures do
    visit_billing('events')
    expect(page).to have_css('#billing-events-table', wait: 10)
    expect(page).to have_css("##{ActionView::RecordIdentifier.dom_id(dead)}")
    expect(page).to have_no_css("##{ActionView::RecordIdentifier.dom_id(done)}")
    expect_axe_clean

    find("#billing-event-view-#{dead.id}").click
    expect(page).to have_css('#billing-event-details', wait: 10)
    expect(page).to have_css('#billing-event-replay-btn')

    expect { click_and_confirm('#billing-event-replay-btn') }.not_to raise_error
    expect(page).to have_css('.alert', text: I18n.t('better_together.billing.events.replayed'), wait: 10)
    expect(dead.reload).to have_attributes(processing_status: 'replayed', last_replay_requested_by_id: steward.id)
    expect(BetterTogether::Billing::ProcessBillingEventJob).to have_been_enqueued.with(dead.id)
  end

  it 'offers no retry for an event that went through (E16)' do
    visit_billing("events/#{done.id}")
    expect(page).to have_css('#billing-event-replay-not-needed', wait: 10)
    expect(page).to have_no_css('#billing-event-replay-btn')
  end
end
