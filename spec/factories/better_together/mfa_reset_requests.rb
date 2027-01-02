# frozen_string_literal: true

FactoryBot.define do
  factory :better_together_mfa_reset_request, class: 'BetterTogether::MfaResetRequest' do
    identity_check { 'Video call, matched the profile photo.' }
  end
end
