# frozen_string_literal: true

require 'rails_helper'

# Stable ids on the plan change section of a subscription a processor renews.
RSpec.describe 'DOM contract: card subscription plan change', :skip_host_setup, type: :request do # rubocop:disable RSpec/DescribeClass
  include_context 'with subscription fixtures'
  include_context 'with processor subscriptions'
  include_context 'with card plan change'
  include_context 'with billing switched on'

  let(:host_platform) { configure_host_platform }

  it 'names the section, the choice and the next-period note', :aggregate_failures do
    sign_in buyer_user
    get better_together.billing_subscription_path(term, locale: :en)

    %w[subscription-plan-change subscription-plan-change-select subscription-plan-change-next-only subscription-plan-change-btn].each do |id|
      expect(response.body).to include(%(id="#{id}"))
    end
  end
end
