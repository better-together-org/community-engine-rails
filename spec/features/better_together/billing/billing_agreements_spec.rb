# frozen_string_literal: true

require 'rails_helper'

# In a real browser, as the steward: the purchase terms start as drafts, can be edited, and are made active from the list.
RSpec.describe 'Billing purchase terms', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers

  include_context 'with builtin billing processors'
  include_context 'with billing switched on'

  let(:host_platform) { configure_host_platform }
  let(:agreement) { BetterTogether::Agreement.find_by!(platform: host_platform, identifier: 'subscription_agreement') }
  let(:requirement) { host_platform.billing_agreement_requirements.find_by!(agreement:) }

  before do
    Current.platform = host_platform
    host_platform.billing_agreement_requirements.destroy_all
    BetterTogether::Billing::PurchaseAgreementSeeds.call(host_platform)
    capybara_login_as_platform_manager
    # Making an agreement active publishes it, so the steward must have accepted the content publishing agreement.
    grant_content_publishing_agreement(BetterTogether::User.find_by!(email: 'manager@example.test').person)
  end

  after { Current.platform = nil }

  it 'opens a draft to edit and makes it active (E10)', :aggregate_failures do
    visit_billing('agreement_requirements')
    expect(page).to have_css('#billing-agreement-requirements-table', wait: 10)
    dom = ActionView::RecordIdentifier.dom_id(requirement)
    expect(page).to have_css("##{dom} .billing-agreement-state-badge", text: I18n.t('better_together.billing.requirements.state_draft'))
    expect_axe_clean

    find("##{dom}_edit_agreement").click
    expect(page).to have_field('agreement[title_en]', with: agreement.title, wait: 10)

    visit_billing('agreement_requirements')
    find("##{dom}_activate").click
    expect(page).to have_css('.alert', text: I18n.t('better_together.billing.requirements.activated'), wait: 10)
    visit_billing('agreement_requirements')
    active = I18n.t('better_together.billing.requirements.state_active')
    expect(page).to have_css("##{dom} .billing-agreement-state-badge", text: active, wait: 10)
    expect(agreement.reload).to be_lifecycle_state_active
    expect(page).to have_no_css("##{dom}_activate")
  end
end
