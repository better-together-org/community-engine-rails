# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Block editor field labels', :as_platform_manager do
  it 'ties every card block text, body and picture label to its field' do
    block = create(:content_card_block)

    get better_together.edit_content_block_path(block, locale: I18n.default_locale)

    document = Nokogiri::HTML5(response.body)
    labelled = document.css('label[for]').map { |label| label['for'] }
    fields = document.css('.card-block-fields input[type=text], .card-block-fields textarea, .card-block-fields input[type=file]')
    expect(fields).not_to be_empty
    expect(fields.map { |field| field['id'] } - labelled).to be_empty
  end
end
