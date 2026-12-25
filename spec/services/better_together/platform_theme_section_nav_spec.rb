# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::PlatformThemeConfig, 'section menu colours' do # rubocop:disable RSpec/DescribeMethod, RSpec/SpecFilePathFormat
  let(:colours) do
    { 'page_bg' => '#ffffff', 'section_nav_bg' => '#fde2bd', 'section_nav_text' => '#332211',
      'section_nav_border' => '#ee722a' }
  end

  it 'writes them as CSS variables and derives dark ones that stay readable' do
    config = described_class.new(colours)

    expect(config.css_variables).to include('--bts-section-nav-bg' => '#fde2bd')
    dark = config.dark_values
    expect(described_class.contrast_ratio(dark['section_nav_text'], dark['section_nav_bg'])).to be >= 4.5
  end

  it 'reports unreadable text on the menu' do
    config = described_class.new(colours.merge('section_nav_text' => '#ffffff'))

    expect(config.low_contrast_pairs.map { |pair| pair.first(2) }).to include(%w[section_nav_text section_nav_bg])
  end

  it 'leaves them optional, so existing themes stay complete' do
    described_class.themes.each_key do |id|
      expect(described_class.contrast_failures(id).map(&:first)).not_to include('section_nav_text')
    end
  end
end
