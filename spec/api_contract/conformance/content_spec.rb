# frozen_string_literal: true

require 'rails_helper'

# One real successful read per documented content operation.
RSpec.describe 'API contract conformance, content', :skip_host_setup, type: :request do
  let(:user) { create(:better_together_user, :confirmed, :platform_manager) }
  let(:headers) { api_auth_headers(user) }

  before { configure_host_platform }

  def expect_readable(name, record) # rubocop:disable Metrics/AbcSize
    get "/api/v1/#{name}", headers: headers
    expect(response).to have_http_status(:ok), response.body
    expect(JSON.parse(response.body)['data']).not_to be_empty
    get "/api/v1/#{name}/#{record.id}", headers: headers
    expect(response).to have_http_status(:ok), response.body
  end

  it 'DOC-3 lists and shows pages as documented' do
    expect_readable('pages', create(:better_together_page, privacy: 'public', published_at: 1.day.ago))
  end

  it 'DOC-3 lists and shows posts as documented' do
    expect_readable('posts', create(:better_together_post, privacy: 'public', published_at: 1.day.ago, creator: user.person))
  end

  it 'DOC-3 lists and shows uploads as documented' do
    expect_readable('uploads', create(:better_together_upload, creator: user.person, privacy: 'public'))
  end

  it 'DOC-3 lists and shows content blocks and their page placements as documented' do
    block = create(:better_together_content_rich_text, privacy: 'public', creator: user.person)
    page = create(:better_together_page, privacy: 'public', published_at: 1.day.ago)
    placement = page.page_blocks.create!(block:, position: 1)

    expect_readable('blocks', block)
    expect_readable('page_blocks', placement)
  end

  it 'DOC-3 lists and shows authorships as documented' do
    post_record = create(:better_together_post, privacy: 'public', creator: user.person)
    expect_readable('authorships', BetterTogether::Authorship.create!(authorable: post_record, author: user.person, position: 9))
  end
end
