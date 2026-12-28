# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'better_together/content/blocks/_image' do
  let(:block) { create(:better_together_content_image, caption: nil, attribution: nil) }

  before do
    allow(view).to receive_messages(storage_proxy_url_for: '/media/x.png', media_url_cache_context: 'ctx')
    stub_template 'better_together/content/blocks/_block.html.erb' => '<%= yield %>'
  end

  def render_block
    render partial: 'better_together/content/blocks/image', locals: { image: block }
  end

  it 'shows the picture without a link when link_url is blank' do
    render_block
    expect(rendered).to have_css('img.img-fluid')
    expect(rendered).not_to have_css('a.image-block-link')
  end

  it 'wraps the picture in a link when link_url is set' do
    block.update!(link_url: '/en/past-forays')
    render_block
    expect(rendered).to have_css('a.image-block-link[href="/en/past-forays"] img.img-fluid')
  end

  it 'keeps the caption and links the picture inside the figure' do
    block.update!(caption: 'Poster', link_url: 'https://example.org/p')
    render_block
    expect(rendered).to have_css('figure a.image-block-link[href="https://example.org/p"] img.figure-img')
    expect(rendered).to have_css('figcaption', text: 'Poster')
  end

  it 'names a linked image that has no alt text from its caption' do
    block.update!(alt_text: '', caption: 'Poster', link_url: 'https://example.org/p')
    render_block
    expect(rendered).to have_css('a.image-block-link[aria-label="Poster"]')
  end

  it 'falls back to the address when there is no alt text or caption' do
    block.update!(alt_text: '', link_url: '/en/past-forays')
    render_block
    expect(rendered).to have_css('a.image-block-link[aria-label="/en/past-forays"]')
  end

  it 'leaves the link name to the alt text when there is one' do
    block.update!(alt_text: 'Foray poster', link_url: '/en/past-forays')
    render_block
    expect(rendered).to have_css('a.image-block-link:not([aria-label])')
  end
end
