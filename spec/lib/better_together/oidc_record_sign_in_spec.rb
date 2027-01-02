# frozen_string_literal: true

require 'rails_helper'

# Only a sign-in the person made, and that is kept in a session, moves auth_time.
RSpec.describe BetterTogether::Oidc, '.record_sign_in' do
  let(:user) { find_or_create_test_user('member@example.test', 'SecureTest123!@#', :user) }
  let(:session) { {} }

  def record(strategy)
    auth = instance_double(Warden::Proxy, winning_strategy: strategy, raw_session: session, env: {})
    described_class.record_sign_in(user, auth)
    session[described_class::SIGNED_IN_AT]
  end

  it 'records a sign-in that is stored' do
    expect(record(nil)).to be_present
  end

  it 'ignores a request authenticated by a token that stores no session' do
    expect(record(instance_double(Warden::Strategies::Base, store?: false))).to be_nil
  end
end
