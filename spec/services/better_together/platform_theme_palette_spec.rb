# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::PlatformThemeConfig, 'primary and secondary colours' do # rubocop:disable RSpec/DescribeMethod, RSpec/SpecFilePathFormat
  let(:colours) do
    { 'primary' => '#243542', 'primary_text' => '#ffffff', 'secondary' => '#243542', 'secondary_text' => '#ffffff',
      'accent_dark' => '#b8480f', 'page_bg' => '#ffffff' }
  end

  it 'gives Bootstrap the colour and its rgb parts, so text and background utilities follow the theme' do
    css = described_class.new(colours).to_css

    expect(css).to include('--bts-primary-rgb: 36, 53, 66;', '--bs-primary-rgb: var(--bts-primary-rgb)',
                           '--bs-secondary-rgb: var(--bts-secondary-rgb)', '--bts-share-hover: var(--bts-accent-dark)')
  end

  it 'leaves secondary and share colours alone when a theme does not set them' do
    css = described_class.new('primary' => '#243542').to_css

    expect(css).not_to include('--bs-secondary', '--bts-share-hover')
  end

  it 'derives readable dark values and reports unreadable light ones' do
    dark = described_class.new(colours).dark_values

    expect(described_class.contrast_ratio(dark['secondary_text'], dark['secondary'])).to be >= 4.5
    failing = described_class.new(colours.merge('secondary_text' => '#333333')).low_contrast_pairs
    expect(failing.map { |fg, bg, _| [fg, bg] }).to include(%w[secondary_text secondary])
  end
end
