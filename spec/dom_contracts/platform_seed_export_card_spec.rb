# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the seed export card on the platform page. Docs screenshot specs and feature specs
# target these identifiers.
RSpec.describe 'Platform seed export card DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:locale) { I18n.default_locale }
  let(:tenant) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform') }

  let(:host_manager) { BetterTogether.user_class.find_by!(email: 'manager@example.test') }

  after { FileUtils.rm_rf(BetterTogether::Seeds::ExportJob.directory(tenant)) }

  it 'renders the card with a start button before any export' do
    get better_together.platform_path(tenant, locale:)

    expect(parsed_response.at_css('#seed-export form[action$="/seed_export"] #seed-export-start-btn')).to be_present
  end

  it 'renders the ready alert and download link after an export' do # rubocop:disable RSpec/MultipleExpectations
    BetterTogether::Seeds::ExportJob.perform_now(tenant.id, host_manager.id)

    get better_together.platform_path(tenant, locale:)

    expect(parsed_response.at_css('#seed-export #seed-export-ready')).to be_present
    expect(parsed_response.at_css('#seed-export a#seed-export-download-btn')['href']).to end_with('/seed_download')
  end

  it 'renders progress, not the start button, while an export is queued' do # rubocop:disable RSpec/MultipleExpectations
    tenant.update_column(:settings, { 'seed_export' => { 'status' => 'queued' } }) # rubocop:disable Rails/SkipsModelValidations

    get better_together.platform_path(tenant, locale:)

    expect(parsed_response.at_css('#seed-export #seed-export-progress')).to be_present
    expect(parsed_response.at_css('#seed-export-start-btn')).to be_nil
  end
end
