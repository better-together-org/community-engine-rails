# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the provider switch and the signing keys page.
RSpec.describe 'Platform identity provider DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:locale) { I18n.default_locale }
  let(:dom) { ActionView::RecordIdentifier.dom_id(platform) }

  before { platform.update!(identity_provider_enabled: false) }

  it 'offers the switch with its help text and the way to the keys' do
    get better_together.edit_platform_path(locale:, id: platform.slug)
    doc = parsed_response

    switch = doc.at_css("input[type=checkbox]##{dom}_identity_provider_enabled")
    expect(switch['aria-describedby']).to eq("#{dom}_identity_provider_enabled_help")
    expect(doc.at_css("##{dom}_identity_provider_enabled_help").text).to include(platform.oidc_issuer)
    expect(doc.at_css("##{dom}_signing_keys_link")).to be_present
  end

  it 'lists keys with a rotate control only while the provider is on' do
    get better_together.platform_oidc_signing_keys_path(platform, locale:)
    expect(parsed_response.at_css('#oidc-signing-keys-unavailable')).to be_present
    expect(parsed_response.at_css('#rotate-oidc-signing-key-btn')).to be_nil

    platform.update!(identity_provider_enabled: true)
    key = BetterTogether::OidcSigningKey.current_for!(platform)
    get better_together.platform_oidc_signing_keys_path(platform, locale:)

    doc = Nokogiri::HTML(response.body)
    expect(doc.at_css('#rotate-oidc-signing-key-btn')).to be_present
    expect(doc.at_css('#revoke-oidc-signing-keys-btn')).to be_present
    expect(doc.at_css("#oidc-signing-keys-table ##{ActionView::RecordIdentifier.dom_id(key)}")).to be_present
    expect(response.body).not_to include('PRIVATE KEY')
  end
end
