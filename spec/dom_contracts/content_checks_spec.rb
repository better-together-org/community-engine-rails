# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Content checks settings DOM contract', :as_user, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:locale) { I18n.default_locale }
  let(:platform) { configure_host_platform }

  after { BetterTogether.clear_adapters!(:content_monitoring) }

  it 'exposes the notice without a consent control when no outside service is chosen', :aggregate_failures do
    get better_together.settings_path(locale:)

    expect(response.body).to include('id="content-checks"')
    expect(response.body).not_to include('give-scanning-consent')
  end

  it 'exposes the consent control for a third-party service' do
    choose_scanner(platform)

    get better_together.settings_path(locale:)

    expect(Nokogiri::HTML(response.body).at_css('#content-checks #give-scanning-consent [type=submit]')).to be_present
  end

  it 'refuses consent to a service that is not the one chosen' do
    choose_scanner(platform)

    post better_together.scanning_consent_path(locale:), params: { provider: 'another' }

    expect(response).to have_http_status(:not_found)
  end
end
