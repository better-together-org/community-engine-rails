# frozen_string_literal: true

require 'rails_helper'

# In a real browser on two hostnames: a hosted platform's steward reads and accepts the host's billing agreements and sees the
# hosting plan page, and the host's steward sees every hosted platform and suspends and resumes one.
RSpec.describe 'Billing for hosted platforms', :js, :multi_host, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers
  include BetterTogether::BillingJourneyHelpers

  include_context 'with clean billing processors'
  include_context 'with builtin billing processors'
  include_context 'with billing switched on'

  let(:password) { 'SecureTest123!@#' }
  let!(:host_platform) { configure_host_platform }
  let!(:hosted) { create_platform_on_hostname('hosted.mds.localhost', name: 'Garden Club') }
  let!(:agreements) { BetterTogether::Billing::HostedAgreementSeeds.call(host_platform) }
  let(:hosted_steward) do
    # Accounts belong to one platform, so this one is made as the hosted platform's.
    user = Current.set(platform: hosted) { find_or_create_test_user('hosted-steward@example.test') }
    role = BetterTogether::Role.find_by(identifier: 'platform_steward') || create(:better_together_role, identifier: 'platform_steward')
    hosted.person_platform_memberships.find_or_create_by!(member: user.person) do |membership|
      membership.assign_attributes(role:, status: 'active')
    end
    user
  end
  let(:host_name) { 'host.mds.localhost' }

  before do
    # The host's domain row is what makes 127.0.0.1 resolve to the host; a first attempt can start without it.
    heal_platform_domain(host_platform)
    Current.platform = host_platform
    agreements.each_value { |agreement| agreement.update!(lifecycle_state: 'active') }
    hosted_steward
    # The hosted platform outlives examples, so start it unsuspended.
    hosted.billing_hosted_account&.update!(status: 'active', suspension_reason: nil)
  end

  after { Current.platform = nil }

  def sign_in_on(hostname, email)
    visit multi_host_url(hostname, new_user_session_path(locale: I18n.default_locale))
    fill_in 'user[email]', with: email
    fill_in 'user[password]', with: password
    click_button 'Sign In'
    expect(page).to have_no_current_path(new_user_session_path(locale: I18n.default_locale), wait: 10)
  end

  def visit_host_billing(tail) = visit(multi_host_url(host_name, billing_path(tail)))

  def accept_on_hosted_page(mode, identifier)
    read_and_tick_all_agreements([identifier])
    find("#billing-hosted-accept-#{mode}").click
    expect(page).to have_css('.alert', text: 'Agreement accepted', wait: 15)
  end

  it 'has the hosted steward accept the billing agreement, then the local one (F6)', :aggregate_failures do
    sign_in_on('hosted.mds.localhost', 'hosted-steward@example.test')
    visit multi_host_url('hosted.mds.localhost', billing_path('hosted_billing'))
    expect(page).to have_css('#billing-hosted-billing-modes', wait: 10)
    expect(page).to have_css('#billing-hosted-merchant-unavailable')

    accept_on_hosted_page('billing', 'hosted_platform_billing_agreement')
    expect(BetterTogether::Billing::HostedBilling.accepted?(hosted, :billing)).to be(true)

    visit multi_host_url('hosted.mds.localhost', billing_path('hosted_billing'))
    accept_on_hosted_page('local', 'hosted_local_billing_agreement')
    expect(BetterTogether::Billing::HostedBilling.accepted?(hosted, :local)).to be(true)
  end

  it 'shows the hosted steward the hosting plan page (F7)' do
    sign_in_on('hosted.mds.localhost', 'hosted-steward@example.test')
    visit multi_host_url('hosted.mds.localhost', billing_path('hosting_plan'))
    expect(page).to have_css('#billing-hosting-plan-page', wait: 10)
    expect(page).to have_css('#billing-hosting-plan-none')
  end

  it 'has the host steward suspend a hosted platform and resume it (F7)', :aggregate_failures do
    grant_hosted_billing(hosted)
    host_platform.update!(host_url: "http://#{host_name}")
    heal_platform_domain(host_platform)
    capybara_login_as_platform_manager
    Capybara.reset_session!
    sign_in_on(host_name, BetterTogether::BillingJourneyHelpers::STEWARD_EMAIL)
    visit_host_billing('hosted_platforms')
    expect(page).to have_css('#billing-hosted-platforms-table', wait: 10)
    row = find('#billing-hosted-platforms-table tr', text: 'Garden Club')

    row.find('input[name=reason]').set('Unpaid hosting')
    row.find('input[type=submit][value=Suspend]').click
    Timeout.timeout(15) { sleep 0.2 until BetterTogether::Billing::HostedBilling.suspended?(hosted.reload) }

    visit_host_billing('hosted_platforms')
    row = find('#billing-hosted-platforms-table tr', text: 'Garden Club')
    expect(row).to have_text('Unpaid hosting')
    row.find('input[type=submit][value=Resume], button', match: :first).click
    Timeout.timeout(15) { sleep 0.2 while BetterTogether::Billing::HostedBilling.suspended?(hosted.reload) }
  end
end
