# frozen_string_literal: true

require 'rails_helper'

# ST-4: a steward rotates keys. AP-3: nobody else does.
RSpec.describe 'Signing key management', :no_auth do
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:path) { better_together.rotate_platform_oidc_signing_keys_path(platform, locale: I18n.default_locale) }

  before { platform.update!(identity_provider_enabled: true) }

  it 'lets a platform manager rotate the key' do
    old = BetterTogether::OidcSigningKey.current_for!(platform)
    find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager)
    login('manager@example.test', 'SecureTest123!@#')

    post path

    expect(response).to have_http_status(:see_other)
    expect(old.reload).to be_retiring
  end

  it 'lets a manager withdraw a leaked key after the provider is turned off' do
    old = BetterTogether::OidcSigningKey.current_for!(platform)
    platform.update!(identity_provider_enabled: false)
    find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager)
    login('manager@example.test', 'SecureTest123!@#')

    expect { post path, params: { revoke: '1' } }.not_to change(BetterTogether::OidcSigningKey, :count)
    expect(old.reload).to be_retired
  end

  # The host dashboard routes do not exist for anyone without platform management.
  it 'does not let an ordinary member or a visitor rotate it' do
    old = BetterTogether::OidcSigningKey.current_for!(platform)

    expect { post path }.to raise_error(ActionController::RoutingError)
    find_or_create_test_user('user@example.test', 'SecureTest123!@#', :user)
    login('user@example.test', 'SecureTest123!@#')
    expect { post path }.to raise_error(ActionController::RoutingError)

    expect(old.reload).to be_active
  end
end
