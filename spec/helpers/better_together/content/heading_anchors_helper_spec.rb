# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Content::HeadingAnchorsHelper do
  def ids(html)
    Nokogiri::HTML5.fragment(helper.with_heading_anchors(html)).css('h1, h2, h3, h4').map { |h| h['id'] }
  end

  it 'makes an id from the heading words, numbering repeats' do
    expect(ids('<h2>A</h2><h3>Annual reports</h3><h2>A</h2>')).to eq(%w[section-a section-annual-reports section-a-2])
  end

  it 'keeps an id already there and leaves empty or small headings alone' do
    expect(ids('<h2 id="mine">A</h2><h2> </h2><h4>B</h4>')).to eq(['mine', nil, nil])
  end

  it 'numbers repeats across the blocks of one page' do
    expect(ids('<h2>A</h2>') + ids('<h2>A</h2><h2>A 2</h2>')).to eq(%w[section-a section-a-2 section-a-2-2])
  end
end
