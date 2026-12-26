# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Seeds::ExpireUploadsJob do
  let!(:client) { stub_s3_storage }

  def import_aged(age, **attributes)
    create(:better_together_seed_import, service_name: 'test', storage_key: "seed-import-#{SecureRandom.uuid}",
                                         **attributes).tap { |import| import.update_columns(updated_at: age.ago) }
  end

  it 'aborts a week-old unfinished upload and removes its archive', :aggregate_failures do
    import = import_aged(8.days, status: 'uploading', upload_id: 'upload-1')

    described_class.perform_now

    expect(import.reload).to have_attributes(status: 'cancelled', storage_key: nil)
    expect(operations(client)).to include(:abort_multipart_upload, :delete_object)
  end

  it 'keeps the outcome of a finished import while removing what was left of it', :aggregate_failures do
    import = import_aged(8.days, status: 'failed', failure_reason: 'Unreadable.')

    described_class.perform_now

    expect(import.reload).to have_attributes(status: 'failed', storage_key: nil)
  end

  it 'leaves recent imports and ones a worker holds', :aggregate_failures do
    recent = import_aged(6.days, status: 'previewed')
    held = import_aged(8.days, status: 'planting')

    held.with_run_lock { Thread.new { described_class.perform_now }.join }

    expect(recent.reload.storage_key).to be_present
    expect(held.reload).to have_attributes(status: 'planting')
    expect(held.storage_key).to be_present
  end
end
