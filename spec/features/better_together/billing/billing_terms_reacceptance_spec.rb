# frozen_string_literal: true

require 'rails_helper'

# In a real browser: the notice that follows a payer around, and accepting the changed terms.
RSpec.describe 'Accepting changed subscription terms', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper
  include BetterTogether::BillingJourneyHelpers

  include_context 'with clean billing processors'
  include_context 'with builtin billing processors'
  include_context 'with billing switched on'
  include_context 'with subscription fixtures'
  include_context 'with processor subscriptions'

  let(:host_platform) { configure_host_platform }
  let(:locale) { I18n.default_locale }
  let(:agreement) { BetterTogether::Agreement.find_by!(platform: host_platform, identifier: 'subscription_agreement') }

  before { Current.platform = host_platform }

  after do
    agreement.update!(title: 'Subscription Agreement') # the test database is not reset between runs
    Current.platform = nil
  end

  def open_the_notice(term)
    change_subscription_agreement
    capybara_sign_in_user(buyer_user.email, password)
    check_the_notice
    click_link 'billing-terms-notice-link'
    expect(page).to have_css("##{ActionView::RecordIdentifier.dom_id(term, :show_page)}", wait: 10)
  end

  def check_the_notice
    visit "/#{locale}/billing"
    expect(page).to have_css('#billing-terms-notice')
    expect_axe_clean
  end

  def accept_the_terms
    read_and_tick_all_agreements(['subscription_agreement'])
    click_button 'subscription-accept-btn'
  end

  shared_examples 'a payer accepting from the notice' do
    it 'clears the notice once the terms are accepted', :aggregate_failures do
      open_the_notice(term)
      accept_the_terms

      expect(page).to have_no_css('#billing-terms-notice', wait: 15)
      expect(agreement.reload.accepted_by?(buyer)).to be(true)
    end
  end

  context 'with a subscription a processor renews' do
    let(:term) { start_processor_subscription }

    it_behaves_like 'a payer accepting from the notice'
  end

  context 'with a subscription paid in cash' do
    let(:term) { start_subscription(at: Time.current) }

    it_behaves_like 'a payer accepting from the notice'
  end
end
