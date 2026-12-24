# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Geography::PlaceVersion do
  { 'a region' => :geography_region, 'a settlement' => :geography_settlement }.each do |label, factory|
    context "with #{label}" do
      let(:place) { create(factory) }
      let!(:old) { create(:geography_place_version, place:, valid_to: Date.new(2015, 11, 29)) }
      let!(:current) { create(:geography_place_version, place:, name: 'New', valid_from: Date.new(2015, 11, 30)) }

      it 'resolves the version in force on a date', :aggregate_failures do
        expect(place.version_on(Date.new(2011, 1, 1))).to eq(old)
        expect(place.current_version).to eq(current)
        expect(place.version_on(Date.new(1999, 1, 1))).to be_nil
      end

      it 'resolves the same from preloaded versions' do
        loaded = place.class.includes(:versions).find(place.id)

        expect(loaded.version_on(Date.new(2011, 1, 1))).to eq(old)
      end

      it "never returns another place's versions" do
        other = create(factory)

        expect([other.version_on(Date.new(2011, 1, 1)), other.current_version]).to eq([nil, nil])
      end

      it 'is removed with its place' do
        expect { place.destroy! }.to change(described_class, :count).by(-2)
      end
    end
  end

  it 'allows one version per place and start date' do
    version = create(:geography_place_version)

    expect(build(:geography_place_version, place: version.place)).not_to be_valid
  end

  it 'rejects an end before the start' do
    expect(build(:geography_place_version, valid_to: Date.new(1999, 1, 1))).not_to be_valid
  end

  it 'stores a boundary from GeoJSON with its area', :aggregate_failures do
    ring = [[-58.0, 48.9], [-57.9, 48.9], [-57.9, 49.0], [-58.0, 49.0], [-58.0, 48.9]]
    version = create(:geography_place_version)

    version.assign_boundary_from_geojson!({ type: 'Polygon', coordinates: [ring] })

    expect(version.boundary.geometry_type.type_name).to eq('MultiPolygon')
    expect(version.area_km2.to_f).to be_within(5).of(81)
    expect(described_class.without_boundary.find(version.id).attributes).not_to have_key('boundary')
  end

  it 'refuses a geometry without a polygon and keeps the old boundary', :aggregate_failures do
    ring = [[-58.0, 48.9], [-57.9, 48.9], [-57.9, 49.0], [-58.0, 48.9]]
    version = create(:geography_place_version)
    version.assign_boundary_from_geojson!({ type: 'Polygon', coordinates: [ring] })

    expect { version.assign_boundary_from_geojson!({ type: 'Point', coordinates: [-58.0, 48.9] }) }
      .to raise_error(ArgumentError)
    expect(version.reload.area_km2).to be_positive
    expect(version.boundary.num_geometries).to eq(1)
  end

  it 'marks the record changed when the boundary changes' do
    version = create(:geography_place_version, updated_at: 1.day.ago)
    ring = [[-58.0, 48.9], [-57.9, 48.9], [-57.9, 49.0], [-58.0, 48.9]]

    expect { version.assign_boundary_from_geojson!({ type: 'Polygon', coordinates: [ring] }) }
      .to change(version, :updated_at)
  end
end
