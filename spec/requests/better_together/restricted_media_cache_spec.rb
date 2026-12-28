# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Cache headers on stored media', :no_auth do
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:one_pixel_png) do
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=='.unpack1('m')
  end
  let(:user) { create(:better_together_user, :confirmed) }
  let(:person) do
    user.person.tap do |record|
      record.profile_image.attach(io: StringIO.new(one_pixel_png), filename: 'portrait.png', content_type: 'image/png')
    end
  end
  let(:path) { BetterTogether::MediaUrlBuilder.proxy_path_for(person.profile_image) }

  before { platform.update!(privacy: 'public') }

  def privacy(level)
    person.update_columns(privacy: level) # rubocop:disable Rails/SkipsModelValidations
    path
  end

  it 'keeps restricted media out of every cache' do
    privacy('private')
    [{}, { 'Range' => 'bytes=0-10' }].each do |extra|
      sign_in user # the proxy controllers keep no session, so a test sign-in lasts one request
      get path, headers: extra

      expect(response).to have_http_status(:success)
      expect(response.headers['Cache-Control']).to include('private', 'no-store')
      expect(response.headers['Cache-Control']).not_to include('public', 'immutable')
    end
  end

  it 'still lets public media be cached' do
    privacy('public')

    get path

    expect(response).to have_http_status(:ok)
    expect(response.headers['Cache-Control']).to include('public')
  end
end
