# frozen_string_literal: true

require 'rails_helper'

# A steward provisioned the way the new-platform wizard does it (while the host platform is serving
# the request) belongs to the new platform: they sign in on its own domain, and the host operator
# can open the private platform they launched.
RSpec.describe 'Provisioned steward and platform domains', :no_auth, :skip_host_setup do
  let(:password) { 'SecureTest123!@#' }
  let!(:host_platform) { configure_host_platform }
  let!(:host_domain) do
    BetterTogether::PlatformDomain.find_by(platform: host_platform, primary_flag: true) ||
      create(:better_together_platform_domain, :primary, platform: host_platform, hostname: 'host.example.test')
  end
  let(:tenant) do
    Current.set(platform: host_platform) do
      BetterTogether::TenantPlatformProvisioningService.call(
        name: 'Rehearsal', host_url: 'https://rehearsal.example.test', time_zone: 'UTC'
      ).platform.tap { |platform| platform.update!(privacy: 'private') }
    end
  end
  let!(:steward) do
    user = BetterTogether::User.new(
      email: 'steward@rehearsal.example.test', password:, password_confirmation: password,
      person_attributes: { identifier: 'rehearsal-steward', name: 'Steward' }
    )
    provisioned = Current.set(platform: host_platform) do
      BetterTogether::TenantPlatformProvisioningService.provision_steward_for_existing_platform!(platform: tenant, user:)
    end
    provisioned.confirm
    provisioned
  end

  it 'signs the steward in on the new platform domain, not the host domain', :aggregate_failures do
    host! 'rehearsal.example.test'
    post better_together.user_session_path(locale: I18n.default_locale), params: { user: { email: steward.email, password: } }
    expect(response).to have_http_status(:redirect)
    expect(flash[:alert]).to be_blank

    sign_out_all
    host! host_domain.hostname
    post better_together.user_session_path(locale: I18n.default_locale), params: { user: { email: steward.email, password: } }
    expect(response).not_to redirect_to(%r{/en/?\z})
  end

  it 'lets a host steward open the private platform they provisioned' do
    host_steward = create(:better_together_user, :platform_steward, :confirmed, password:, password_confirmation: password)
    host! host_domain.hostname
    post better_together.user_session_path(locale: I18n.default_locale), params: { user: { email: host_steward.email, password: } }

    get better_together.platform_path(tenant, locale: I18n.default_locale)

    expect(response).to have_http_status(:ok)
  end

  def sign_out_all
    delete better_together.destroy_user_session_path(locale: I18n.default_locale)
  end
end
