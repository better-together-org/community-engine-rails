# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Page search title field DOM contract', :as_platform_manager, type: :request do
  let(:record) { create(:better_together_page, platform: BetterTogether::Platform.find_by(host: true)) }

  it 'renders a labelled input per locale inside its own container' do
    get better_together.edit_page_path(record.slug, locale: I18n.default_locale)

    field = Nokogiri::HTML5(response.body).at_css('#page-seo-title-field')
    expect(field).to be_present
    I18n.available_locales.each do |locale|
      input = field.at_css("input[name='page[seo_title_#{locale}]']")
      expect(input).to be_present
      expect(field.at_css("label[for='#{input['id']}']")).to be_present
    end
  end
end
