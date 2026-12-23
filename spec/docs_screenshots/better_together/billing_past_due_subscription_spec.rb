# frozen_string_literal: true

require 'rails_helper'

# Screenshots of a subscription whose renewal a vendor could not take: the status, and the date paid up to.
RSpec.describe 'Billing past due subscription', :as_user, :js, type: :feature do # rubocop:disable RSpec/DescribeClass
  include_context 'with subscription fixtures'
  include_context 'with billing switched on'

  let(:buyer) { BetterTogether::User.find_by!(email: 'user@example.test').person }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after { Current.platform = nil }

  it 'captures the past due subscription page' do
    term = start_subscription
    term.pay_subscription.update_columns( # rubocop:disable Rails/SkipsModelValidations
      type: 'Pay::Subscription', status: 'past_due', current_period_start: Time.utc(2027, 2, 28, 15),
      current_period_end: Time.utc(2027, 3, 31, 15)
    )

    BetterTogether::CapybaraScreenshotEngine.capture(
      'billing_subscription_past_due',
      device: :both,
      metadata: { locale: I18n.default_locale, role: 'user', feature_set: 'billing_subscriptions',
                  flow: 'billing_subscription_past_due', source_spec: self.class.metadata[:file_path] },
      callouts: [{ id: 'through', selector: '#subscription-through', title: 'Paid through',
                   bullets: ['The end of the last paid period, not of the unpaid one.'] }],
      narrative: {
        title: 'A subscription with an unpaid renewal',
        audience: %w[end_user],
        journey_step: 'As a subscriber whose card was declined, I see that I am past due and how far I have paid.',
        callouts: [{ id: 'through', title: 'Paid through', description: 'The last day covered by a payment.' }],
        accessibility_notes: 'The status is a text badge; the date is in a labelled description list.'
      }
    ) do
      capybara_login_as_user
      visit "/#{I18n.default_locale}/billing/subscriptions/#{term.id}"
      expect(page).to have_css('#subscription-through', text: 'February 28, 2027')
    end
  end
end
