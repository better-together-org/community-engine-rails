# frozen_string_literal: true

require 'rails_helper'

# Stable identifiers the following feature specs, screenshots and styles target.
RSpec.describe 'Follow controls DOM contract', :no_auth, :notices, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:platform) { configure_host_platform }
  let(:locale) { I18n.default_locale }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let(:category) { create(:category, platform:) }
  let(:member) { notice_member(platform) }
  let!(:topic) do
    create(:better_together_post, platform:, community:, privacy: 'community', categories: [category],
                                  published_at: 1.day.ago)
  end

  before do
    Current.platform = platform
    notice_community_member(community, member)
    login(member.email, 'SecureTest123!@#')
  end

  def page_ids
    Nokogiri::HTML(response.body).css('[id]').map { |node| node['id'] }
  end

  it 'identifies the watch control on a post' do
    get better_together.post_path(topic, locale:)

    expect(page_ids).to include("follow-toggle-#{topic.id}")
  end

  it 'identifies the follow panel on a community' do
    get better_together.community_path(community, locale:)

    expect(page_ids).to include('community-follows', 'community-follows-heading', "follow-toggle-#{community.id}",
                                "follow-toggle-#{category.id}")
  end
end
