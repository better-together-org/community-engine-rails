# frozen_string_literal: true

require 'rails_helper'

# ST-2: only current members of a client's community are admitted.
RSpec.describe BetterTogether::Oidc::Eligibility do
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:user) { find_or_create_test_user('member@example.test', 'SecureTest123!@#', :user) }
  let(:community) { create(:better_together_community) }
  let(:application) do
    BetterTogether::OauthApplication.new(platform:, community_id: community.id, scopes: 'openid')
  end

  before do
    platform.update!(identity_provider_enabled: true)
    BetterTogether::ChecksRequiredAgreements.unaccepted_required_agreements(user.person).each do |agreement|
      create(:better_together_agreement_participant, agreement:, participant: user.person, person: user.person,
                                                     accepted_at: Time.current)
    end
  end

  def refusal
    described_class.refusal(user:, application:, platform:)
  end

  it 'admits a current member and refuses one whose term has ended' do
    membership = create(:better_together_person_community_membership, joinable: community, member: user.person,
                                                                      status: 'active')
    expect(refusal).to be_nil

    membership.update_columns(starts_at: 2.months.ago, ends_at: 1.month.ago) # rubocop:disable Rails/SkipsModelValidations

    expect(refusal).to eq(:not_a_member)
  end
end
