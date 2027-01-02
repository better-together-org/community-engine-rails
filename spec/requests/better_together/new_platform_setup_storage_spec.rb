# frozen_string_literal: true

require 'rails_helper'

# The wizard's storage step: the host's storage is the default, and a platform's own bucket is used only once it works.
RSpec.describe 'New platform setup: storage step', :as_platform_manager do # rubocop:disable RSpec/DescribeClass
  let(:locale) { I18n.default_locale }
  let(:suffix) { SecureRandom.hex(6) }
  let(:draft) do
    get better_together.new_platform_setup_path(locale:)
    BetterTogether::Platform.order(created_at: :desc).first
  end
  let(:bucket_params) do
    { service_type: 's3_compatible', endpoint: 'https://s3.example.com', bucket: "tenant-#{suffix}", region: 'garage',
      access_key_id: 'AKIDEXAMPLE', secret_access_key: 'not-a-real-secret' }
  end
  let(:connection) { instance_double(BetterTogether::Storage::ConnectionTest) }
  let(:passing) { BetterTogether::Storage::ConnectionTest::Result.new(true, 'ok') }
  let(:failing) { BetterTogether::Storage::ConnectionTest::Result.new(false, 'AccessDenied') }
  let(:submit) do
    lambda do |attributes|
      post better_together.new_platform_setup_step_create_storage_path(platform_id: draft.to_param, locale:),
           params: { storage_configuration: attributes }
    end
  end
  let(:seed_import_path) { better_together.new_platform_setup_step_seed_import_path(platform_id: draft.to_param, locale:) }

  before do
    allow(BetterTogether::Storage::ConnectionTest).to receive(:new).and_return(connection)
    allow(connection).to receive(:call).and_return(passing)
    post better_together.new_platform_setup_step_update_welcome_path(platform_id: draft.to_param, locale:), params: { locale: locale.to_s }
    post better_together.new_platform_setup_step_create_platform_identity_path(platform_id: draft.to_param, locale:),
         params: { platform: { name: "Tenant #{suffix}", description: 'A place.', host_url: "https://tenant-#{suffix}.example.com",
                               time_zone: 'UTC', privacy: 'private' } }
    draft.reload # the wizard now addresses the platform by its chosen name
    post better_together.new_platform_setup_step_create_domain_path(platform_id: draft.to_param, locale:), params: { skip_step: '1' }
    post better_together.new_platform_setup_step_create_steward_account_path(platform_id: draft.to_param, locale:),
         params: { user: { email: "steward-#{suffix}@example.com", password: '!StrongPass12345?', password_confirmation: '!StrongPass12345?',
                           person_attributes: { identifier: "steward-#{suffix}", name: 'Steward', description: 'First steward.' } } }
    post better_together.new_platform_setup_step_create_invite_members_path(platform_id: draft.to_param, locale:), params: { skip_step: '1' }
  end

  it 'offers the default and a bucket form', :aggregate_failures do
    get better_together.new_platform_setup_step_storage_path(platform_id: draft.to_param, locale:)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('new-platform-setup-storage-default-btn', 'new-platform-setup-storage-form')
  end

  it "keeps the host's storage when skipped", :aggregate_failures do
    post better_together.new_platform_setup_step_create_storage_path(platform_id: draft.to_param, locale:), params: { skip_step: '1' }

    expect(response).to redirect_to(seed_import_path)
    expect(draft.reload.active_storage_configuration).to be_nil
  end

  it 'uses a bucket that passes its test', :aggregate_failures do
    submit.call(bucket_params)

    expect(response).to redirect_to(seed_import_path)
    expect(draft.reload.active_storage_configuration).to have_attributes(bucket: "tenant-#{suffix}", health_status: 'ok')
  end

  it 'does not use a bucket that fails its test, and never shows the keys', :aggregate_failures do
    allow(connection).to receive(:call).and_return(failing)

    submit.call(bucket_params)

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include('new-platform-setup-storage-failure', 'AccessDenied')
    expect(response.body).not_to include('not-a-real-secret')
    expect(draft.reload.active_storage_configuration).to be_nil
  end

  it 'saves nothing from a bucket that fails its test' do
    allow(connection).to receive(:call).and_return(failing)

    submit.call(bucket_params)

    expect(draft.storage_configurations).to be_empty
  end

  it 'keeps the saved keys when a correction leaves them blank', :aggregate_failures do
    submit.call(bucket_params)

    submit.call(bucket_params.merge(bucket: "fixed-#{suffix}", access_key_id: '', secret_access_key: ''))

    expect(draft.storage_configurations.count).to eq(1)
    expect(draft.reload.active_storage_configuration).to have_attributes(bucket: "fixed-#{suffix}", secret_access_key: 'not-a-real-secret')
    get better_together.new_platform_setup_step_storage_path(platform_id: draft.to_param, locale:)
    expect(response.body).not_to include('AKIDEXAMPLE', 'not-a-real-secret')
  end

  it 'does not send the saved keys to a new endpoint', :aggregate_failures do
    submit.call(bucket_params)

    submit.call(bucket_params.merge(endpoint: 'https://elsewhere.example.com', access_key_id: '', secret_access_key: ''))

    expect(response).to have_http_status(:unprocessable_content)
    expect(connection).to have_received(:call).once
    expect(draft.reload.active_storage_configuration.endpoint).to eq('https://s3.example.com')
  end

  it 'leaves a working bucket in place when a change fails its test', :aggregate_failures do
    allow(connection).to receive(:call).and_return(passing, failing)
    submit.call(bucket_params)

    submit.call(bucket_params.merge(bucket: "other-#{suffix}"))

    expect(draft.reload.active_storage_configuration).to have_attributes(bucket: "tenant-#{suffix}", health_status: 'ok')
  end

  it 'records a failed re-test of unchanged settings' do
    allow(connection).to receive(:call).and_return(passing, failing)
    submit.call(bucket_params)

    submit.call(bucket_params.merge(access_key_id: '', secret_access_key: ''))

    expect(draft.reload.active_storage_configuration).to have_attributes(health_status: 'failed')
  end

  it 'forgets a passed test when a key is changed elsewhere' do
    submit.call(bucket_params)
    configuration = draft.reload.active_storage_configuration

    configuration.update!(secret_access_key: 'another-secret')

    expect(configuration.health_status).to be_nil
  end

  it 'refuses to point storage that holds files somewhere else', :aggregate_failures do
    submit.call(bucket_params)
    configuration = draft.reload.active_storage_configuration
    create(:better_together_seed_import, platform: draft, service_name: configuration.storage_key, storage_key: "seed-import-#{suffix}")

    submit.call(bucket_params.merge(bucket: "other-#{suffix}"))

    expect(response).to have_http_status(:unprocessable_content)
    expect(configuration.reload.bucket).to eq("tenant-#{suffix}")
    BetterTogether::SeedImport.for_platform(draft).update_all(storage_key: nil) # rubocop:disable Rails/SkipsModelValidations
  end

  it 'forgets a passed test when the bucket is changed elsewhere' do
    submit.call(bucket_params)
    configuration = draft.reload.active_storage_configuration

    configuration.update!(bucket: "moved-#{suffix}")

    expect(configuration.health_status).to be_nil
  end

  it 'has no storage step for a wizard started before it existed', :aggregate_failures do
    wizard = BetterTogether::Wizard.for_platform(draft)
                                   .find_by(identifier: BetterTogether::NewPlatformSetupWizardBuilder::IDENTIFIER)
    wizard.wizard_steps.where(identifier: 'storage').delete_all
    wizard.wizard_step_definitions.find_by(identifier: 'storage').destroy!

    submit.call(bucket_params)

    expect(response).to have_http_status(:not_found)
    expect(draft.reload.active_storage_configuration).to be_nil
    expect(wizard.reload.completed?).to be false
  end

  it 'accepts only a bucket, not a local disk', :aggregate_failures do
    submit.call(bucket_params.merge(service_type: 'local'))

    expect(response).to have_http_status(:unprocessable_content)
    expect(draft.reload.active_storage_configuration).to be_nil
    expect(draft.storage_configurations).to be_empty
  end

  it 'refuses an import into storage that has not passed its test', :aggregate_failures do
    submit.call(bucket_params)
    draft.reload.active_storage_configuration.update_columns(health_status: 'failed') # rubocop:disable Rails/SkipsModelValidations
    file = Rack::Test::UploadedFile.new(StringIO.new('x'), 'application/gzip', original_filename: 'packet.tar.gz')

    post better_together.new_platform_setup_step_create_seed_import_path(platform_id: draft.to_param, locale:), params: { packet: file }

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include('seed-import-error')
    expect(BetterTogether::SeedImport.current_for(draft)).to be_nil
  end
end
