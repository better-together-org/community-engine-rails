# frozen_string_literal: true

require 'rails_helper'

# ST-1: only a platform manager registers a client that can learn who someone is.
RSpec.describe BetterTogether::OauthApplication do
  let(:platform) { BetterTogether::Platform.find_by(host: true) }

  def application(owner)
    build(:better_together_oauth_application, owner:, platform:, scopes: 'openid email')
  end

  it 'accepts identity scopes from a platform manager' do
    manager = find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager)

    expect(application(manager.person)).to be_valid
  end

  it 'refuses identity scopes from anyone else' do
    member = find_or_create_test_user('user@example.test', 'SecureTest123!@#', :user)

    record = application(member.person)

    expect(record).not_to be_valid
    expect(record.errors).to be_added(:scopes, :identity_needs_manager)
  end
end
