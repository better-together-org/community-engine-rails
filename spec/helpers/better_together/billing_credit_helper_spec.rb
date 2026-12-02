# frozen_string_literal: true

require 'rails_helper'

module BetterTogether # :nodoc:
  RSpec.describe BillingCreditHelper do
    describe '#billing_promotion_status_badge' do
      let(:badge_for) do
        lambda do |**states|
          promotion = instance_double(Billing::Promotion, active?: true, exhausted?: false, ended?: false, started?: true, **states)
          Capybara.string("<div>#{helper.billing_promotion_status_badge(promotion)}</div>")
        end
      end

      it 'says On for a promotion that is open now, not a boolean' do
        expect(badge_for.call).to have_css('.promotion-status-badge.bg-success', text: 'On', exact_text: true)
      end

      it 'says Off for a promotion that is switched off' do
        expect(badge_for.call(active?: false)).to have_css('.promotion-status-badge.bg-secondary', text: 'Off', exact_text: true)
      end
    end
  end
end
