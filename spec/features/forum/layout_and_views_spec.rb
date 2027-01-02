# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Forum layout and view switching', :js, :no_auth, :skip_host_setup, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) { configure_host_platform }
  let(:locale) { I18n.default_locale }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let(:user) { create(:better_together_user, :confirmed, password: 'SecureTest123!@#') }
  let(:category) { create(:category, platform:, name: 'w' * 80, color: '#777777') }
  let!(:topic) do
    create(:better_together_post, title: 'x' * 120, platform:, community:, privacy: 'public',
                                  published_at: 1.day.ago).tap { |post| post.categories << category }
  end

  before do
    Current.platform = platform
    platform.update!(feature_gate_rollouts: { 'forum_views' => 'stable' })
    create(:better_together_person_community_membership, joinable: community, member: user.person, status: 'active',
                                                         role: BetterTogether::Role.find_default('community_member', platform:))
    capybara_sign_in_user(user.email, 'SecureTest123!@#')
  end

  after { Current.platform = nil }

  def sideways_scroll
    page.evaluate_script('document.documentElement.scrollWidth - document.documentElement.clientWidth')
  end

  it 'wraps long titles and category names on a phone screen' do
    page.current_window.resize_to(360, 800)
    visit better_together.post_path(topic, locale:)

    expect(page).to have_css('h1', text: topic.title)
    expect(sideways_scroll).to be <= 0
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  it 'stays on the community Posts tab after changing view' do
    visit "#{better_together.community_path(community, locale:)}#posts"
    within('#community-posts') do
      click_button I18n.t('better_together.view_switcher.change_view')
      click_button I18n.t('better_together.view_switcher.button_label',
                          view: I18n.t('better_together.view_switcher.types.topics'))
    end

    expect(page).to have_css('#community-posts #topics-list')
    expect(page.current_url).to end_with('#posts')
  end
end
