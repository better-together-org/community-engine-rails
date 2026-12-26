# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the category colour field that the docs screenshot targets.
RSpec.describe 'Category colour field DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  it 'renders a hex colour input on the category form with a saved value' do
    category = create(:event_category, color: '#0072B2')

    get "/#{I18n.default_locale}/host/categories/#{category.slug}/edit"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('name="category[color]"')
    expect(response.body).to include('value="#0072B2"')
    expect(response.body).to include('pattern="#[0-9A-Fa-f]{6}"')
  end

  it 'shows the form again, not an error page, for a value that is not a colour', :aggregate_failures do
    category = create(:category, color: nil)

    patch "/#{I18n.default_locale}/host/categories/#{category.slug}", params: { category: { color: 'blue' } }

    expect(response).not_to have_http_status(:internal_server_error)
    expect(response.body).to include('value="blue"')
    expect(category.reload.color).to be_blank
  end

  it 'renders the preview, swatches, enable switch and labelled inputs', :aggregate_failures do
    category = create(:category, color: '#0072B2')

    get "/#{I18n.default_locale}/host/categories/#{category.slug}/edit"

    page = Nokogiri::HTML(response.body)
    expect(page.at_css('#category_color_color_field .color-preview')).to be_present
    expect(page.at_css('#category_color_enabled')).to be_present
    expect(page.css('#category_color_color_field button[data-color]').size).to eq(BetterTogether::Category::SWATCHES.size)
    %w[category_identifier category_icon category_position].each do |id|
      expect(page.at_css("label[for='#{id}']")).to be_present
    end
  end
end
