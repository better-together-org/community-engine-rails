# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Geography::BoundaryCredit do
  let(:boundary) do
    RGeo::Geographic.spherical_factory(srid: 4326)
                    .parse_wkt('MULTIPOLYGON (((-58 48, -57 48, -57 49, -58 48)))')
  end

  def space(source, drawn: boundary)
    BetterTogether::Geography::Space.new(boundary: drawn, metadata: { 'boundary_source' => source }.compact)
  end

  def credit(source, **) = described_class.for_space(space(source, **))

  it 'credits OpenStreetMap with its licence and a link to the object', :aggregate_failures do
    result = credit({ 'osm_type' => 'relation', 'osm_id' => 2_805_426 })

    expect(result.to_h).to eq(attribution: 'Boundary: OpenStreetMap (ODbL)',
                              attribution_url: 'https://www.openstreetmap.org/relation/2805426')
  end

  it 'translates the credit' do
    I18n.with_locale(:fr) do
      expect(credit({ 'osm_type' => 'way', 'osm_id' => 1 }).label).to start_with('Limite')
    end
  end

  it 'links the copyright page when the id is not a number' do
    expect(credit({ 'osm_type' => 'way', 'osm_id' => 'abc' }).attribution_url)
      .to eq('https://www.openstreetmap.org/copyright')
  end

  it 'credits nothing without a boundary or a recorded OpenStreetMap object', :aggregate_failures do
    expect(credit({ 'osm_type' => 'relation', 'osm_id' => 1 }, drawn: nil)).to be_nil
    expect(credit(nil)).to be_nil
    expect(credit({ 'status' => 'no_polygon' })).to be_nil
    expect(credit({ 'osm_type' => 'other', 'osm_id' => 1 })).to be_nil
    expect(described_class.for_space(nil)).to be_nil
  end
end
