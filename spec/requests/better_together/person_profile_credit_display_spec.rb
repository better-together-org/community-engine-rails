# frozen_string_literal: true

require 'rails_helper'

# A profile lists a person's pages and posts only where those records show their contributors.
RSpec.describe 'Profile credits and contributor display', :no_auth do
  let(:locale) { I18n.default_locale }
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:user) { create(:better_together_user, :confirmed) }
  let(:writer) { user.person }
  let!(:page_record) { published(:better_together_page, 'Shoreline guide') }
  let!(:post_record) { published(:better_together_post, 'Harvest notes') }

  before { writer.update_columns(privacy: 'public') } # rubocop:disable Rails/SkipsModelValidations

  def published(factory, title)
    record = create(factory, title:, privacy: 'public', published_at: 1.day.ago)
    BetterTogether::Authorship.create!(authorable: record, author: writer, role: 'author')
    BetterTogether::Authorship.create!(authorable: record, author: writer, role: 'editor')
    record
  end

  def profile
    get better_together.person_path(writer, locale:)
    expect(response).to have_http_status(:ok)
    Capybara.string(response.body).find('main', match: :first).text
  end

  it 'lists the records while contributor display is on' do
    expect(profile).to include('Shoreline guide', 'Harvest notes')
  end

  describe 'with contributor display off' do
    before { platform.update!(contributors_display_visibility: 'off') }

    it 'does not list them to a visitor' do
      expect(profile).not_to include('Shoreline guide', 'Harvest notes')
    end

    it 'still lists them to the person themselves' do
      login(user.email, user.password)

      expect(profile).to include('Shoreline guide', 'Harvest notes')
    end

    it 'lists a record that turns its own display on' do
      page_record.update!(contributors_display_visibility: 'on')

      expect(profile).to include('Shoreline guide')
    end
  end
end
