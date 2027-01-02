# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::PlatformThemeConfig, 'content width and header layout' do # rubocop:disable RSpec/DescribeMethod, RSpec/SpecFilePathFormat
  it 'limits the content column only when a width is chosen' do
    expect(described_class.new('content_width' => 'narrow').to_css).to include('--bts-content-width: 860px;',
                                                                               'main .container')
    expect(described_class.new('page_bg' => '#ffffff').to_css).not_to include('--bts-content-width')
  end

  it 'rejects other widths and layouts' do
    bad = described_class.errors_for('content_width' => '100%', 'header_layout' => 'sideways')

    expect(bad.map(&:first)).to eq(%w[content_width header_layout])
  end
end
