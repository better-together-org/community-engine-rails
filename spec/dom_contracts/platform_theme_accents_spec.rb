# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Theme accent settings DOM contract', :as_platform_manager, type: :request do
  let(:platform) { BetterTogether::Platform.find_by!(host: true) }

  it 'offers the new colours and choices' do
    get "/#{I18n.default_locale}/platforms/#{platform.slug}/edit"
    html = response.parsed_body

    %w[nav_active_bg nav_active_text footer_border heading heading_size email_link_icon].each do |key|
      expect(html.at_css("#platform_theme_#{key}")).to be_present, "missing #{key}"
    end
  end

  it 'names the field when a value is not allowed' do
    platform.theme = { 'heading_size' => 'huge' }

    expect(platform).not_to be_valid
    expect(platform.errors[:theme].join).to include('heading_size')
  end
end
