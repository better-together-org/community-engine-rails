# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::HazardAlerts::Source do
  describe '#display_name' do
    let(:config) { { 'province' => 'nl' } }
    let(:source) do
      create(:hazard_alerts_source, identifier: 'eccc-nl', provider_key: 'environment_canada', config:)
    end

    it 'reads as the provider name, not the seed identifier' do
      expect(source.display_name).to eq('Environment and Climate Change Canada (NL)')
    end

    it 'adds the identifier when two sources read the same' do
      create(:hazard_alerts_source, identifier: 'eccc-nl-backup', provider_key: 'environment_canada',
                                    config:)

      expect(source.display_name).to eq('Environment and Climate Change Canada (NL) · eccc-nl')
    end

    it 'falls back to the identifier for an unknown provider' do
      expect(build(:hazard_alerts_source, identifier: 'other', provider_key: 'gone').display_name).to eq('other')
    end
  end
end
