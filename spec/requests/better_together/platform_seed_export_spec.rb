# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Platform seed export' do # rubocop:disable RSpec/DescribeClass
  let(:locale) { I18n.default_locale }
  let(:tenant) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform', privacy: 'private') }

  let(:host_manager) { BetterTogether.user_class.find_by!(email: 'manager@example.test') }

  after { FileUtils.rm_rf(BetterTogether::Seeds::ExportJob.directory(tenant)) }

  context 'when a host platform manager', :as_platform_manager do
    it 'shows the export card to a host platform manager' do
      get better_together.platform_path(tenant, locale:)

      expect(response.body).to include('id="seed-export"', 'seed-export-start-btn')
    end

    it 'queues an export' do
      expect { post better_together.seed_export_platform_path(tenant, locale:) }
        .to have_enqueued_job(BetterTogether::Seeds::ExportJob).with(tenant.id, host_manager.id)

      expect(response).to have_http_status(:see_other)
      expect(BetterTogether::Seeds::ExportJob.state(tenant.reload)).to include(status: 'queued')
    end

    it 'downloads the finished archive', :aggregate_failures do
      BetterTogether::Seeds::ExportJob.perform_now(tenant.id, host_manager.id)

      get better_together.seed_download_platform_path(tenant, locale:)

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq('application/gzip')
    end

    it 'does not offer an export to a manager who did not prepare it', :aggregate_failures do
      BetterTogether::Seeds::ExportJob.perform_now(tenant.id, host_manager.id)
      state = tenant.reload.settings['seed_export'].merge('viewer_id' => SecureRandom.uuid)
      tenant.update_column(:settings, tenant.settings.merge('seed_export' => state))

      get better_together.seed_download_platform_path(tenant, locale:)
      expect(response).to have_http_status(:not_found)

      get better_together.platform_path(tenant, locale:)
      expect(response.body).not_to include('seed-export-download-btn')
      expect(response.body).to include('seed-export-start-btn')
    end

    it 'has nothing to download before an export exists' do
      get better_together.seed_download_platform_path(tenant, locale:)

      expect(response).to have_http_status(:not_found)
    end
  end

  context 'when signed in without any role on the platform', :as_user do
    it 'refuses to queue an export', :aggregate_failures do
      expect { post better_together.seed_export_platform_path(tenant, locale:) }
        .not_to have_enqueued_job(BetterTogether::Seeds::ExportJob)
      expect(response).not_to have_http_status(:see_other)
    end
  end
end
