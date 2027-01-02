# frozen_string_literal: true

# What every alert provider must satisfy. The including spec defines `provider`
# (stubbed to read recorded responses) and `scope`.
RSpec.shared_examples 'a hazard alert provider' do
  let(:result) { provider.fetch(scope) }

  it 'returns a result that says whether it is complete' do
    expect(result.complete).to be(true).or be(false)
  end

  it 'gives every alert a unique identity and a title in its own language' do
    keys = result.alerts.map(&:external_key)

    expect(keys).to all(be_a(String).and(be_present))
    expect(keys).to eq(keys.uniq)
    expect(result.alerts.map { |alert| alert.texts.dig(alert.default_language, 'title') }).to all(be_present)
  end

  it 'uses Common Alerting Protocol values' do
    result.alerts.each do |alert|
      expect(alert.severity).to be_in(%w[Extreme Severe Moderate Minor Unknown])
      expect(alert.urgency).to be_in(%w[Immediate Expected Future Past Unknown])
      expect(alert.certainty).to be_in(%w[Observed Likely Possible Unlikely Unknown])
      expect(alert.category).to be_in(%w[Geo Met Safety Security Rescue Fire Health Env Transport Infra CBRNE Other])
    end
  end

  it 'declares ranked levels with a label and colours' do
    levels = provider.level_scheme.levels

    expect(levels).not_to be_empty
    expect(levels.map(&:rank)).to eq(levels.map(&:rank).uniq)
    levels.each do |level|
      expect(I18n.exists?(level.label_key)).to be(true), "missing #{level.label_key}"
      expect([level.colour, level.text_colour]).to all(match(/\A#\h{6}\z/))
    end
  end

  it 'gives geometry only as polygons' do
    types = result.alerts.filter_map { |alert| alert.geometry && alert.geometry['type'] }

    expect(types - %w[Polygon MultiPolygon]).to be_empty
  end
end
