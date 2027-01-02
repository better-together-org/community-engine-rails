# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::PlatformThemeConfig, '#to_css' do
  subject(:css) { described_class.new('primary' => '#243542', 'secondary' => '#7a3b12').to_css }

  it 'themes outline buttons, keeping the page text colour in either mode', :aggregate_failures do
    %w[primary secondary].each do |token|
      expect(css).to include(".btn-outline-#{token} { --bs-btn-color: var(--bs-emphasis-color); " \
                             "--bs-btn-border-color: var(--bts-#{token});")
    end
  end

  it 'themes secondary badges with their text colour' do
    expect(css).to include('.badge.text-bg-secondary, .badge.bg-secondary { background-color: var(--bts-secondary)')
  end

  it 'leaves an unthemed platform alone' do
    expect(described_class.new({}).to_css).to eq('')
  end
end
