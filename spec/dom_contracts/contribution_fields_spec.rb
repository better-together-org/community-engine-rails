# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the contributor fields targeted by spec/docs_screenshots/better_together/contribution_fields_spec.rb.
RSpec.describe 'Contributor fields DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  include ActionView::RecordIdentifier

  let(:locale) { I18n.default_locale }
  let!(:credited) { create(:better_together_person, name: 'Credited Person') }
  let!(:unrelated) { create(:better_together_person, name: 'Unrelated Person') }
  let!(:post_record) do
    create(:better_together_post, author: credited, platform: BetterTogether::Platform.find_by(host: true))
  end

  before { configure_host_platform }

  it 'renders only the credited person as an option and searches for the rest' do
    get better_together.edit_post_path(post_record, locale:)

    fieldset = Nokogiri::HTML(response.body).at_css("##{dom_id(post_record, :contributors)}")
    entry = fieldset.at_css('.contribution-entry')
    select = entry.at_css('select[data-better_together--contribution-assignments-target="personSelect"]')
    expect(select.css('option').pluck('value').compact_blank).to eq([credited.id])
    expect(select['data-better_together--slim-select-options-value']).to include('resource_search')
    expect(fieldset.to_html).not_to include(unrelated.id)
    expect(entry.at_css('input[name$="[pages]"]')).to be_present
  end
end
