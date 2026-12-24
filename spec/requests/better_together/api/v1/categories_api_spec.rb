# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'BetterTogether::Api::V1::Categories (AC-F8, AC-X5)', :no_auth do
  let(:platform) { configure_host_platform }
  let(:editor) { create(:better_together_user, :confirmed, :platform_manager) }
  let(:member) { create(:better_together_user, :confirmed) }
  let!(:category) { create(:category, platform:) }
  let(:url) { '/api/v1/categories' }

  def headers_for(user)
    api_auth_headers(user, token: api_sign_in_and_get_token(user))
  end

  def patch_color(user, color)
    patch "#{url}/#{category.id}", headers: headers_for(user), params: {
      data: { type: 'categories', id: category.id, attributes: { color: } }
    }.to_json
  end

  def ids
    JSON.parse(response.body)['data'].map { |row| row['id'] }
  end

  it 'lists categories for an editor and nothing for a member', :aggregate_failures do
    get url, params: { filter: { identifier: category.identifier } }, headers: headers_for(editor)
    expect(ids).to eq([category.id])

    get url, headers: headers_for(member)
    expect(ids).to be_empty
  end

  it 'lets an editor set the colour', :aggregate_failures do
    patch_color(editor, '#009E73')

    expect(response).to have_http_status(:ok)
    expect(category.reload.color).to eq('#009E73')
  end

  it 'refuses a bad value and refuses a member', :aggregate_failures do
    patch_color(editor, 'green')
    expect(response).to have_http_status(:unprocessable_content)

    patch_color(member, '#009E73')
    expect(response).to have_http_status(:not_found)
    expect(category.reload.color).to be_nil
  end

  it 'leaves another platform’s categories out' do
    other = create(:category, platform: create(:better_together_platform))

    get url, headers: headers_for(editor)

    expect(ids).not_to include(other.id)
  end

  it 'refuses a signed-out request' do
    get url, headers: { 'Accept' => 'application/vnd.api+json' }

    expect(response).to have_http_status(:unauthorized)
  end
end
