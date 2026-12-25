# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::PlatformThemeConfig, 'menu, footer, heading and email link settings' do # rubocop:disable RSpec/DescribeMethod, RSpec/SpecFilePathFormat
  let(:settings) do
    { 'page_bg' => '#ffffff', 'nav_active_bg' => '#b8480f', 'nav_active_text' => '#ffffff', 'footer_border' => '#ee722a',
      'heading' => '#243542', 'heading_size' => 'compact', 'email_link_icon' => 'disabled' }
  end

  it 'writes rules for each setting that is chosen' do
    css = described_class.new(settings).to_css

    expect(css).to include('--bts-h1-size: 2rem;', 'var(--bts-nav-active-bg)', 'border-top: 4px solid var(--bts-footer-border)',
                           '--bs-heading-color: var(--bts-heading)', 'content: none')
  end

  it 'changes nothing for settings left unset or left at shown' do
    css = described_class.new('page_bg' => '#ffffff', 'email_link_icon' => 'enabled').to_css

    expect(css).not_to include('content: none', 'footer-border', '--bs-heading-color', '--bts-h1-size', 'nav-active')
  end

  it 'derives a readable dark heading' do
    dark = described_class.new(settings).dark_values

    expect(described_class.contrast_ratio(dark['heading'], dark['page_bg'])).to be >= 4.5
  end

  it 'rejects values outside the choices and reports unreadable menu text' do
    bad = described_class.errors_for('heading_size' => 'huge', 'email_link_icon' => 'maybe')
    failing = described_class.new(settings.merge('nav_active_text' => '#c0c0c0')).low_contrast_pairs

    expect(bad.map(&:first)).to eq(%w[heading_size email_link_icon])
    expect(failing.map(&:first)).to include('nav_active_text')
  end
end
