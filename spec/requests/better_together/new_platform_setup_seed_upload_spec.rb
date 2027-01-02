# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'New platform setup direct packet upload', :as_platform_manager do
  let(:locale) { I18n.default_locale }
  let(:part_size) { BetterTogether::Seeds::DirectUpload::PART_SIZE }
  let(:byte_size) { part_size + 10 }
  let(:draft) do
    get better_together.new_platform_setup_path(locale:)
    BetterTogether::Platform.order(created_at: :desc).first
  end
  let!(:client) { stub_s3_storage }

  def path(action)
    better_together.public_send("new_platform_setup_step_#{action}_path", platform_id: draft.to_param, locale:)
  end

  def start(filename: 'packet.tar.gz', size: byte_size, modified: 1000)
    post path(:start_seed_upload), params: { filename:, byte_size: size, modified: }, as: :json
    response.parsed_body
  end

  def uploaded(*parts)
    client.stub_responses(:list_parts, parts: parts, is_truncated: false)
  end

  before { uploaded }

  it 'opens a multipart upload and lets this address send parts to the bucket', :aggregate_failures do # IMP-1
    state = start

    expect(response).to have_http_status(:ok)
    expect(state).to include('part_size' => part_size, 'part_count' => 2, 'stored' => [])
    import = BetterTogether::SeedImport.find(state['import_id'])
    expect(import).to be_uploading
    expect(import.upload_id).to eq('upload-1')
    rules = client.api_requests.find { |r| r[:operation_name] == :put_bucket_cors }[:params]
    rule = rules.dig(:cors_configuration, :cors_rules, 0)
    expect(rule).to include(allowed_origins: ['http://www.example.com'], allowed_methods: ['PUT'])
  end

  it 'resumes the same file, naming the parts storage already holds', :aggregate_failures do # IMP-1
    first = start
    uploaded(stored_part(1, part_size), stored_part(2, 4)) # the second part arrived short

    second = start

    expect(second['import_id']).to eq(first['import_id'])
    expect(operations(client).count(:put_bucket_cors)).to eq(2) # the address may have changed since it was opened
    expect(second['stored']).to eq([1])
  end

  it 'opens a new upload for a changed or different file, ending the earlier one', :aggregate_failures do
    first = start
    changed = start(modified: 2000)
    again = start(filename: 'other.tar.gz')
    back = start

    expect([changed, again, back].map { |state| state['import_id'] }).not_to include(first['import_id'])
    expect(BetterTogether::SeedImport.for_platform(draft).uploading.pluck(:id)).to eq([back['import_id']])
    post path(:sign_seed_upload_part), params: { import_id: back['import_id'], part_number: 1 }, as: :json
    expect(response).to have_http_status(:ok)
  end

  it 'starts over when storage has dropped the unfinished upload', :aggregate_failures do
    first = start
    client.stub_responses(:list_parts, 'NoSuchUpload', { parts: [], is_truncated: false })

    second = start

    expect(response).to have_http_status(:ok)
    expect(second['import_id']).not_to eq(first['import_id'])
    expect(BetterTogether::SeedImport.find(first['import_id'])).to be_cancelled
  end

  it 'keeps a checked packet current while another upload is unfinished', :aggregate_failures do
    checked = create(:better_together_seed_import, platform: draft, status: 'previewed')

    start

    expect(BetterTogether::SeedImport.current_for(draft)).to eq(checked)
  end

  it 'signs one part of the open upload and no other', :aggregate_failures do
    state = start

    post path(:sign_seed_upload_part), params: { import_id: state['import_id'], part_number: 2 }, as: :json
    expect(response.parsed_body['url']).to include('objects.example.test/packets/seed-import-', 'partNumber=2', 'uploadId=upload-1')

    post path(:sign_seed_upload_part), params: { import_id: state['import_id'], part_number: 3 }, as: :json
    expect(response).to have_http_status(:unprocessable_content)

    post path(:sign_seed_upload_part), params: { import_id: SecureRandom.uuid, part_number: 1 }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
  end

  it 'joins a full set of parts and queues the check', :aggregate_failures do # IMP-1, IMP-2
    state = start
    uploaded(stored_part(1, part_size), stored_part(2, 10))

    expect { post path(:complete_seed_upload), params: { import_id: state['import_id'] }, as: :json }
      .to have_enqueued_job(BetterTogether::Seeds::PreviewJob).with(state['import_id'])

    expect(response.parsed_body['location']).to include('seed_import')
    expect(BetterTogether::SeedImport.find(state['import_id'])).to have_attributes(status: 'staged', upload_id: nil)
    expect(operations(client)).to include(:complete_multipart_upload)
  end

  it 'does not join an upload with parts missing', :aggregate_failures do
    state = start
    uploaded(stored_part(1, part_size))

    post path(:complete_seed_upload), params: { import_id: state['import_id'] }, as: :json

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.parsed_body['stored']).to eq([1])
    expect(operations(client)).not_to include(:complete_multipart_upload)
  end

  it 'refuses a wrong file type, an empty or oversized packet and a second import while one runs', :aggregate_failures do
    start(filename: 'packet.zip')
    expect(response).to have_http_status(:unprocessable_content)
    start(size: 0)
    expect(response).to have_http_status(:unprocessable_content)
    start(size: BetterTogether::Seeds::BlobPolicy.max_archive_bytes + 1)
    expect(response).to have_http_status(:unprocessable_content)

    create(:better_together_seed_import, platform: draft, status: 'queued')
    start
    expect(response.parsed_body['error']).to eq(I18n.t('better_together.new_platform_setup_steps.seed_import_running'))
    expect(operations(client)).not_to include(:create_multipart_upload)
  end

  it 'gives its refusals in the language of the page', :aggregate_failures do
    post better_together.new_platform_setup_step_start_seed_upload_path(platform_id: draft.to_param, locale: :fr),
         params: { filename: 'notes.txt', byte_size:, modified: 1 }, as: :json

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.parsed_body['error'])
      .to eq(I18n.t('better_together.new_platform_setup_steps.upload_errors.wrong_type', locale: :fr))
  end

  it 'refuses someone who may not provision platforms', :no_auth do
    platform = create(:better_together_platform)

    post better_together.new_platform_setup_step_start_seed_upload_path(platform_id: platform.to_param, locale:),
         params: { filename: 'packet.tar.gz', byte_size: 10 }, as: :json

    expect(response).not_to have_http_status(:ok)
    expect(operations(client)).not_to include(:create_multipart_upload)
  end
end
