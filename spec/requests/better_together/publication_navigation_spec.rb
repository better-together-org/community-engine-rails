# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Publication navigation', :no_auth do
  let(:locale) { I18n.default_locale }

  it 'links the list from the header only once a publication is published' do
    get better_together.new_user_session_path(locale:)
    expect(response.body).not_to include('publications-nav')

    create(:better_together_publication, privacy: 'public', published_at: 1.day.ago,
                                         community: BetterTogether::Platform.find_by(host: true).community)
    get better_together.new_user_session_path(locale:)
    expect(response.body).to include('publications-nav')
  end
end
