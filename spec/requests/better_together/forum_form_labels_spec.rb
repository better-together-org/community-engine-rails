# frozen_string_literal: true

require 'rails_helper'

# Every control needs a label that points at it, whether or not the host generates form ids by default.
RSpec.describe 'Forum form labels', :as_platform_manager do
  let(:locale) { I18n.default_locale }

  def unlabelled(selector)
    page = Nokogiri::HTML(response.body)
    labelled = page.css('label[for]').map { |label| label['for'] }
    controls = page.css(selector).reject { |control| control['aria-label'] || labelled.include?(control['id']) }
    controls.map { |control| control['name'] }
  end

  it 'labels the selects on the new post form' do
    get better_together.new_post_path(locale:)

    expect(response).to have_http_status(:ok)
    expect(unlabelled("select[name^='post[']")).to be_empty
  end

  it 'labels the safety queue filters' do
    get better_together.safety_cases_path(locale:)

    expect(response).to have_http_status(:ok)
    expect(unlabelled('select[name="status"], select[name="lane"], select[name="harm_level"]')).to be_empty
  end
end
