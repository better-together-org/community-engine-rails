# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Geocoding::Configuration do
  it 'rejects an unsupported fallback' do
    expect { described_class.new.regional_override(label: 'x', host: 'h', countries: %w[CA], fallback: :bogus) }
      .to raise_error(ArgumentError, /fallback/)
  end

  it 'requires countries or regions' do
    expect { described_class.new.regional_override(label: 'x', host: 'h') }.to raise_error(ArgumentError)
  end

  it 'replaces an override with the same label' do
    config = described_class.new
    2.times { config.regional_override(label: 'x', host: 'h', countries: %w[CA]) }

    expect(config.overrides.size).to eq(1)
  end
end
