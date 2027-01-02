# frozen_string_literal: true

FactoryBot.define do
  factory :better_together_seed_import, class: 'BetterTogether::SeedImport' do
    platform factory: %i[better_together_platform]
    filename { 'packet.tar.gz' }
    storage_key { "seed-import-#{SecureRandom.uuid}" }
    service_name { ActiveStorage::Blob.service.name.to_s }
    byte_size { 1 }
    status { 'staged' }
  end
end
