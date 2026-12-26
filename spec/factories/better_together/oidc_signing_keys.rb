# frozen_string_literal: true

FactoryBot.define do
  factory :better_together_oidc_signing_key, class: 'BetterTogether::OidcSigningKey' do
    platform { BetterTogether::Platform.find_by(host: true) || association(:better_together_platform) }

    trait :retiring do
      status { 'retiring' }
      superseded_at { Time.current }
    end
  end
end
