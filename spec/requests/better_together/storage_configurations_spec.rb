# frozen_string_literal: true

require 'rails_helper'

# Specs for platform-admin storage configuration management.
# Nested under /host/platforms/:platform_id/storage_configurations.
# All actions require manage_platform permission (enforced via route constraint + Pundit).
RSpec.describe 'BetterTogether::StorageConfigurationsController', :as_platform_manager do
  let(:locale) { I18n.default_locale }
  let(:regular_user) { create(:better_together_user, :confirmed) }
  # Host platform — :as_platform_manager grants its role on the host platform
  # specifically, so per-platform-scoped authorization requires the resource
  # under test to actually be on that same platform.
  let(:platform) { BetterTogether::Platform.find_by(host: true) }

  def index_path
    platform_storage_configurations_path(platform, locale:)
  end

  def new_path
    new_platform_storage_configuration_path(platform, locale:)
  end

  def edit_path(config)
    edit_platform_storage_configuration_path(platform, config, locale:)
  end

  def activate_path(config)
    activate_platform_storage_configuration_path(platform, config, locale:)
  end

  def destroy_path(config)
    platform_storage_configuration_path(platform, config, locale:)
  end

  # ---------------------------------------------------------------------------
  # GET index
  # ---------------------------------------------------------------------------
  describe 'GET /host/platforms/:platform_id/storage_configurations' do
    let!(:config) { create(:better_together_storage_configuration, platform:, name: 'My Local Store') }

    it 'returns 200' do
      get index_path
      expect(response).to have_http_status(:ok)
    end

    it 'displays the configuration name' do
      get index_path
      expect_html_content('My Local Store')
    end

    it 'does not show configurations from other platforms' do
      other_platform = create(:better_together_platform,
                              identifier: "other-#{SecureRandom.hex(6)}",
                              host_url: "http://other-#{SecureRandom.hex(6)}.test")
      other_config = create(:better_together_storage_configuration, platform: other_platform, name: 'Other Store')
      get index_path
      expect(response.body).not_to include(other_config.name)
    end

    it 'redirects signed-in non-managers away from index' do
      sign_in regular_user

      get index_path

      expect(response).to have_http_status(:not_found)
    end
  end

  # ---------------------------------------------------------------------------
  # GET new
  # ---------------------------------------------------------------------------
  describe 'GET /host/platforms/:platform_id/storage_configurations/new' do
    it 'renders the new form' do
      get new_path
      expect(response).to have_http_status(:ok)
    end

    it 'includes the name field' do
      get new_path
      expect(response.body).to include('storage_configuration[name]')
    end

    it 'includes the service_type field' do
      get new_path
      expect(response.body).to include('storage_configuration[service_type]')
    end

    it 'redirects signed-in non-managers away from new' do
      sign_in regular_user

      get new_path

      expect(response).to have_http_status(:not_found)
    end
  end

  # ---------------------------------------------------------------------------
  # GET edit
  # ---------------------------------------------------------------------------
  describe 'GET /host/platforms/:platform_id/storage_configurations/:id/edit' do
    let!(:config) { create(:better_together_storage_configuration, platform:, name: 'Edit Me') }

    it 'renders the edit form' do
      get edit_path(config)
      expect(response).to have_http_status(:ok)
    end

    it 'displays the configuration name in the form' do
      get edit_path(config)
      expect_html_content('Edit Me')
    end
  end

  # ---------------------------------------------------------------------------
  # POST create — local storage
  # ---------------------------------------------------------------------------
  describe 'POST /host/platforms/:platform_id/storage_configurations (local)' do
    let(:valid_local_params) do
      { storage_configuration: { name: 'Local Disk', service_type: 'local' } }
    end

    it 'creates a local storage configuration and redirects' do
      expect do
        post index_path, params: valid_local_params
      end.to change(BetterTogether::StorageConfiguration, :count).by(1)

      expect(response).to have_http_status(:see_other)
      follow_redirect!
      expect(response).to have_http_status(:ok)
    end

    it 'rejects creation with missing name' do
      expect do
        post index_path, params: { storage_configuration: { service_type: 'local' } }
      end.not_to change(BetterTogether::StorageConfiguration, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  # ---------------------------------------------------------------------------
  # POST create — S3 storage
  # ---------------------------------------------------------------------------
  describe 'POST /host/platforms/:platform_id/storage_configurations (amazon S3)' do
    let(:valid_s3_params) do
      {
        storage_configuration: {
          name: 'Amazon S3',
          service_type: 'amazon',
          bucket: 'my-bucket',
          region: 'us-east-1',
          access_key_id: 'AKIAIOSFODNN7EXAMPLE',
          secret_access_key: 'wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY'
        }
      }
    end

    it 'creates an S3 storage configuration and redirects' do
      expect do
        post index_path, params: valid_s3_params
      end.to change(BetterTogether::StorageConfiguration, :count).by(1)

      expect(response).to have_http_status(:see_other)
    end

    it 'rejects S3 creation when bucket is missing' do
      params = valid_s3_params.deep_dup
      params[:storage_configuration].delete(:bucket)

      expect do
        post index_path, params:
      end.not_to change(BetterTogether::StorageConfiguration, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end

    it 'rejects S3 creation when credentials are missing' do
      params = valid_s3_params.deep_dup
      params[:storage_configuration].delete(:access_key_id)
      params[:storage_configuration].delete(:secret_access_key)

      expect do
        post index_path, params:
      end.not_to change(BetterTogether::StorageConfiguration, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  # ---------------------------------------------------------------------------
  # PATCH update
  # ---------------------------------------------------------------------------
  describe 'PATCH /host/platforms/:platform_id/storage_configurations/:id' do
    let!(:config) { create(:better_together_storage_configuration, platform:, name: 'Original Name') }

    it 'updates the name and redirects' do
      patch platform_storage_configuration_path(platform, config, locale:),
            params: { storage_configuration: { name: 'Updated Name', service_type: 'local' } }

      expect(response).to have_http_status(:see_other)
      expect(config.reload.name).to eq('Updated Name')
    end

    it 'preserves existing S3 credentials when blank values are submitted' do
      s3_config = create(:better_together_storage_configuration, :amazon, platform:)

      patch platform_storage_configuration_path(platform, s3_config, locale:),
            params: {
              storage_configuration: {
                name: 'Updated S3',
                service_type: 'amazon',
                bucket: s3_config.bucket,
                region: s3_config.region,
                access_key_id: '',
                secret_access_key: ''
              }
            }

      expect(response).to have_http_status(:see_other)
      # Credentials should be unchanged (blank values stripped by update_params)
      expect(s3_config.reload.access_key_id).to eq('AKIAIOSFODNN7EXAMPLE')
      expect(s3_config.reload.secret_access_key).to eq('wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY')
    end

    context 'when the endpoint changes' do
      let(:s3_config) { create(:better_together_storage_configuration, :s3_compatible, platform:) }
      let(:new_endpoint) { 'http://other.example.test:3900' }

      let(:change_endpoint) do
        lambda do |access_key_id: '', secret_access_key: ''|
          patch platform_storage_configuration_path(platform, s3_config, locale:),
                params: { storage_configuration: { endpoint: new_endpoint, access_key_id:, secret_access_key: } }
        end
      end

      it 'rejects blank keys and keeps the saved endpoint', :aggregate_failures do
        change_endpoint.call

        expect(response).to have_http_status(:unprocessable_content)
        expect_html_content(I18n.t('better_together.storage_configurations.keys_required'))
        expect(response.body).not_to include(s3_config.access_key_id)
        expect(s3_config.reload.endpoint).to eq('http://garage.example.test:3900')
      end

      it 'saves when both keys are entered again', :aggregate_failures do
        change_endpoint.call(access_key_id: s3_config.access_key_id, secret_access_key: s3_config.secret_access_key)

        expect(response).to have_http_status(:see_other)
        expect(s3_config.reload.endpoint).to eq(new_endpoint)
      end
    end

    it 'rejects update with invalid params' do
      patch platform_storage_configuration_path(platform, config, locale:),
            params: { storage_configuration: { name: '', service_type: 'local' } }

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  # ---------------------------------------------------------------------------
  # DELETE destroy
  # ---------------------------------------------------------------------------
  describe 'DELETE /host/platforms/:platform_id/storage_configurations/:id' do
    let!(:config) { create(:better_together_storage_configuration, platform:) }

    it 'destroys a non-active configuration and redirects' do
      expect do
        delete destroy_path(config)
      end.to change(BetterTogether::StorageConfiguration, :count).by(-1)

      expect(response).to have_http_status(:see_other)
    end

    it 'prevents deletion of the active configuration' do
      platform.update!(storage_configuration_id: config.id)

      expect do
        delete destroy_path(config)
      end.not_to change(BetterTogether::StorageConfiguration, :count)

      expect(response).to have_http_status(:see_other)
      follow_redirect!
      expect(response.body).to include(
        I18n.t('better_together.storage_configurations.cannot_destroy_active')
      )
    end
  end

  # ---------------------------------------------------------------------------
  # PUT activate
  # ---------------------------------------------------------------------------
  describe 'PUT /host/platforms/:platform_id/storage_configurations/:id/activate' do
    let!(:config) { create(:better_together_storage_configuration, platform:, name: 'Primary Store') }

    before do
      # Force a fresh HTTP login for every example in this describe block.
      # The automatic auth helper caches the "already authenticated" state by
      # parent-group description (Thread.current[:__bt_authenticated_description]),
      # so consecutive examples with identical parent descriptions can have their
      # login silently skipped.  An explicit login here guarantees a valid session
      # regardless of what ran before.
      login('manager@example.test', 'SecureTest123!@#')
      # Stub the private rebind helper so activate doesn't need a live AS backend.
      allow_any_instance_of(BetterTogether::StorageConfigurationsController) # rubocop:disable RSpec/AnyInstance
        .to receive(:rebind_active_storage_service)
    end

    it 'sets the configuration as the platform active storage and redirects' do
      put activate_path(config)

      expect(response).to have_http_status(:see_other)
      expect(platform.reload.storage_configuration_id).to eq(config.id)
    end

    it 'shows an activation flash notice' do
      put activate_path(config)
      follow_redirect!

      # I18n value contains single quotes which Rails HTML-escapes to &#39;
      # in the rendered flash partial; use expect_html_content so Nokogiri
      # decodes entities before the string comparison.
      #
      # The controller's activate action sets the notice from the
      # `activated_with_restart` key (it also touches restart.txt and rebinds
      # the active storage service so other app processes pick up the
      # change) - not the older, simpler `activated` key this spec was still
      # asserting against.
      expect_html_content(
        I18n.t('better_together.storage_configurations.activated_with_restart', name: config.name)
      )
    end
  end

  # ---------------------------------------------------------------------------
  # PUT activate for a tenant (non-host) platform — acute storage-isolation fix
  # ---------------------------------------------------------------------------
  describe 'PUT activate on a tenant platform does not rebind shared ActiveStorage service' do
    let(:tenant_platform) do
      create(:better_together_platform,
             identifier: "tenant-#{SecureRandom.hex(6)}",
             host_url: "http://tenant-#{SecureRandom.hex(6)}.test")
    end
    let!(:tenant_config) do
      create(:better_together_storage_configuration, platform: tenant_platform, name: 'Tenant Store')
    end
    let(:tenant_steward) { create(:better_together_user, :confirmed) }

    before do
      role = BetterTogether::Role.find_by(identifier: 'platform_steward')
      BetterTogether::PersonPlatformMembership.create!(
        joinable: tenant_platform, member: tenant_steward.person, role: role, status: 'active'
      )
      sign_in tenant_steward
    end

    it 'authorizes the tenant steward for their own platform config' do
      expect(
        BetterTogether::StorageConfigurationPolicy.new(tenant_steward, tenant_config).activate?
      ).to be true
    end

    it 'keeps a tenant steward away from the host-only activate route', :aggregate_failures do
      expect do
        put activate_platform_storage_configuration_path(tenant_platform, tenant_config, locale:)
      end.to raise_error(ActionController::RoutingError)
      expect(tenant_platform.reload.storage_configuration_id).not_to eq(tenant_config.id)
    end

    context 'when the steward also manages the host platform' do
      before do
        host_role = BetterTogether::Role.find_by(identifier: 'platform_steward')
        BetterTogether::PersonPlatformMembership.create!(
          joinable: platform, member: tenant_steward.person, role: host_role, status: 'active'
        )
      end

      it 'saves the configuration as the platform active storage without rebinding the process default' do
        expect_any_instance_of(BetterTogether::StorageConfigurationsController) # rubocop:disable RSpec/AnyInstance
          .not_to receive(:rebind_active_storage_service)

        put activate_platform_storage_configuration_path(tenant_platform, tenant_config, locale:)

        expect(response).to have_http_status(:see_other)
        expect(tenant_platform.reload.storage_configuration_id).to eq(tenant_config.id)
      end

      it 'shows the per-platform activation notice instead of the restart notice' do
        put activate_platform_storage_configuration_path(tenant_platform, tenant_config, locale:)
        follow_redirect!

        expect_html_content(
          I18n.t('better_together.storage_configurations.activated_for_platform', name: tenant_config.name)
        )
      end
    end
  end

  # ---------------------------------------------------------------------------
  # POST test_connection
  # ---------------------------------------------------------------------------
  describe 'POST test_connection' do
    let!(:config) { create(:better_together_storage_configuration, :s3_compatible, platform:) }
    let(:path) { better_together.test_connection_platform_storage_configuration_path(platform, config, locale:) }

    let(:probe_result) { BetterTogether::Storage::ConnectionTest::Result.new(true, 'ok') }

    before do
      allow(BetterTogether::Storage::ConnectionTest).to receive(:new)
        .and_return(instance_double(BetterTogether::Storage::ConnectionTest, call: probe_result))
    end

    it 'records a passing test and redirects with a notice', :aggregate_failures do
      post path

      expect(response).to have_http_status(:see_other)
      expect(config.reload.health_status).to eq('ok')
      follow_redirect!
      expect_html_content(I18n.t('better_together.storage_configurations.connection_ok', name: config.name))
    end

    context 'when the probe fails' do
      let(:probe_result) { BetterTogether::Storage::ConnectionTest::Result.new(false, 'access_denied') }

      it 'records a failing test and shows the failure message', :aggregate_failures do
        post path

        expect(config.reload.health_status).to eq('failed')
        follow_redirect!
        expect_html_content(I18n.t('better_together.storage_configurations.connection_failed',
                                   name: config.name, message: 'access_denied'))
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Access control — unauthenticated user
  # ---------------------------------------------------------------------------
  describe 'access control' do
    let!(:config) { create(:better_together_storage_configuration, platform:) }

    context 'when not logged in' do
      before { logout }

      # These routes are behind an `authenticated :user` Devise constraint scoped
      # to platform managers. Unauthenticated requests do not match the constraint
      # and receive 404 (Not Found) rather than a sign-in redirect.
      it 'returns 404 for index (route constraint requires platform manager)' do
        get index_path
        expect(response).to have_http_status(:not_found)
      end

      it 'returns 404 for new (route constraint requires platform manager)' do
        get new_path
        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
