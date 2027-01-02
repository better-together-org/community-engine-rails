# frozen_string_literal: true

require 'active_storage/service/s3_service'

# Puts an S3 service with a stubbed client behind a storage service name, so no request leaves the process.
module StubbedS3Storage
  def stub_s3_storage(name = 'test', **)
    service = ActiveStorage::Service::S3Service.new(
      bucket: 'packets', access_key_id: 'key', secret_access_key: 'secret', region: 'us-east-1',
      endpoint: 'https://objects.example.test', force_path_style: true, stub_responses: true, **
    )
    answer_storage_name(name, service)

    client = service.bucket.client
    client.stub_responses(:create_multipart_upload, upload_id: 'upload-1')
    client.stub_responses(:get_bucket_cors, 'NoSuchCORSConfiguration')
    client
  end

  def answer_storage_name(name, service)
    allow(ActiveStorage::Blob.services).to receive(:fetch).and_call_original
    allow(ActiveStorage::Blob.services).to receive(:fetch).with(satisfy { |key| key.to_s == name }) { service }
  end

  def stored_part(number, size)
    { part_number: number, size:, etag: "etag-#{number}" }
  end

  def operations(client)
    client.api_requests.map { |request| request[:operation_name] }
  end
end

RSpec.configure { |config| config.include StubbedS3Storage }
