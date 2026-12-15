# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Content::MediaLibrary do
  let(:platform) { create(:better_together_platform) }
  let(:other_platform) { create(:better_together_platform) }
  let(:person) { create(:better_together_person) }
  let(:png) { Base64.decode64('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==') }

  def image_block(platform:, privacy: 'public', caption: 'Poster', blob: nil)
    block = BetterTogether::Content::Image.new(platform:, privacy:, caption:, alt_text: 'alt', identifier: SecureRandom.hex(4))
    block.media.attach(blob || { io: StringIO.new(png), filename: 'p.png', content_type: 'image/png' })
    block.save!
    block
  end

  def entries = described_class.new(person:, platform:).entries

  it 'lists public Image block images of the platform with their caption', :aggregate_failures do
    block = image_block(platform:)

    expect(entries.map(&:blob)).to eq([block.media.blob])
    expect(entries.first.label).to eq('Poster')
  end

  it 'leaves out private blocks and other platforms', :aggregate_failures do
    image_block(platform:, privacy: 'private')
    image_block(platform: other_platform)

    expect(entries).to be_empty
  end

  it 'shows a file shared by several blocks once' do
    first = image_block(platform:)
    image_block(platform:, caption: 'Again', blob: first.media.blob)

    expect(entries.size).to eq(1)
  end

  it 'leaves out a file whose content-security review is not released' do
    block = image_block(platform:)
    BetterTogether::ContentSecurity::Subject.insert!(
      { id: SecureRandom.uuid, subject_type: block.class.base_class.name, subject_id: block.id,
        active_storage_blob_id: block.media.blob.id, attachment_name: 'media', content_id: SecureRandom.hex(4),
        source_surface: 'spec', storage_ref: 'spec', lifecycle_state: 'quarantined', aggregate_verdict: 'quarantined',
        current_visibility_state: 'private', current_ai_ingestion_state: 'excluded', platform_id: platform.id,
        lock_version: 0, created_at: Time.current, updated_at: Time.current }
    )

    expect(entries).to be_empty
  end
end
