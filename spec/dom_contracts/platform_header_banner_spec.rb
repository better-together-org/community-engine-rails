# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Centred banner header DOM contract', :no_auth, type: :request do
  let(:png) do
    "\x89PNG\r\n\x1A\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\b\x06\x00\x00\x00\x1F\x15\xC4\x89\x00" \
    "\x00\x00\nIDATx\x9Cc\x00\x01\x00\x00\x05\x00\x01\r\n-\xB4\x00\x00\x00\x00IEND\xAEB`\x82".b
  end
  let(:platform) do
    BetterTogether::Platform.find_by!(host: true).tap do |record|
      record.header_banner.attach(io: StringIO.new(png), filename: 'banner.png', content_type: 'image/png')
      record.update!(privacy: 'public', settings: record.settings.to_h.merge('theme' => { 'header_layout' => 'banner' }))
    end
  end

  def social_account
    community = platform.community
    detail = community.contact_detail || community.create_contact_detail!
    detail.social_media_accounts.find_or_create_by!(platform_name: 'Flickr') do |account|
      account.handle = 'example'
      account.privacy = 'public'
    end
  end

  it 'shows a named home link with the banner and the public social links' do
    social_account
    get "/#{I18n.default_locale}/users/sign-in"
    html = response.parsed_body

    expect(html.at_css('#header-banner-home img')['alt']).to eq(platform.community.name)
    expect(html.at_css('#header-banner-social a i.fa-flickr')).to be_present
    expect(html.at_css('header#main-nav.bts-banner-header #social-media-icons.d-md-none')).to be_present
  end

  it 'keeps the standard header when the layout is not chosen' do
    platform.update!(settings: platform.settings.to_h.merge('theme' => {}))
    get "/#{I18n.default_locale}/users/sign-in"

    expect(response.parsed_body.at_css('#header-banner')).to be_nil
  end
end
