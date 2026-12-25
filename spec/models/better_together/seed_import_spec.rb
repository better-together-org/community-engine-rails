# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::SeedImport do
  let(:platform) { create(:better_together_platform) }
  let(:import) { create(:better_together_seed_import, platform:) }

  it 'finds the current import of one platform, ignoring cancelled ones and other platforms', :aggregate_failures do
    import
    create(:better_together_seed_import, platform:, status: 'cancelled')
    other = create(:better_together_seed_import)

    expect(described_class.current_for(platform)).to eq(import)
    expect(described_class.current_for(other.platform)).to eq(other)
  end

  it 'is stalled only when a busy import has not reported for an hour', :aggregate_failures do
    expect(import).not_to be_stalled
    import.update_columns(updated_at: 2.hours.ago)
    expect(import).to be_stalled
    import.status = 'completed'
    expect(import).not_to be_stalled
  end

  it 'is ready to plant only when previewed without errors', :aggregate_failures do
    import.update!(status: 'previewed', report: { errors: [] })
    expect(import).to be_ready_to_plant
    import.update!(report: { errors: [{ message: 'broken' }] })
    expect(import).not_to be_ready_to_plant
  end

  it 'removes its archive when cancelled', :aggregate_failures do
    expect(BetterTogether::Seeds::PacketStore).to receive(:delete).with(import)

    import.cancel!

    expect(import).to be_cancelled
    expect(import.storage_key).to be_nil
  end
end
