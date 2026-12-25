# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'How people are named to each audience', :no_auth do
  let(:locale) { I18n.default_locale }
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:author) { create(:better_together_user, :confirmed).person.tap { |p| p.update!(name: 'Robin Example') } }
  let(:post_record) { create(:better_together_post, privacy: 'public', published_at: 1.day.ago, creator: author) }

  def platform_member(email)
    find_or_create_test_user(email, 'SecureTest123!@#', :user).tap do |user|
      create(:better_together_person_community_membership, member: user.person, joinable: platform.community,
                                                           status: 'active')
    end
  end

  before do
    platform.update!(privacy: 'public', feature_gate_rollouts: { 'public_profiles' => 'stable' })
    create(:comment, commentable: post_record, creator: author, content: 'A public remark')
  end

  it 'gives a signed-out reader a pseudonym with no name, id or profile link (AC-V15, AC-V17)' do
    get better_together.post_path(post_record, locale:)

    comment = Nokogiri::HTML(response.body).at_css('.comment')
    expect(comment.text).not_to include('Robin Example')
    expect(comment.to_html).not_to include(author.id, author.slug)
    expect(comment.at_css('img')['src']).to start_with('data:image/svg+xml')
  end

  it 'names an author on the byline until they opt out of credits (AC-V16)' do
    authored = create(:better_together_post, privacy: 'public', published_at: 1.day.ago, author:)

    get better_together.post_path(authored, locale:)
    expect(Nokogiri::HTML(response.body).at_css('.authors-list').text).to include('Robin Example')

    author.update_columns(anonymous_credits: true) # rubocop:disable Rails/SkipsModelValidations
    get better_together.post_path(authored, locale:)
    expect(Nokogiri::HTML(response.body).at_css('.authors-list').to_html).not_to include('Robin Example', author.slug)
  end

  it 'does not name a private person hosting an event to signed-out visitors (AC-V17)' do
    event = create(:event, privacy: 'public')
    event.event_hosts.destroy_all
    event.event_hosts.create!(host: author)

    get better_together.event_path(event, locale:)

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include('Robin Example', author.slug)
  end

  it 'never serves a fragment cached for a member to a signed-out visitor (AC-V19)' do
    original = [ActionController::Base.perform_caching, ActionController::Base.cache_store]
    ActionController::Base.perform_caching = true
    ActionController::Base.cache_store = :memory_store
    member = platform_member('identity-cache@example.test')
    written = Hash.new { |hash, audience| hash[audience] = [] }
    audience = nil
    record = ->(event) { written[audience] << event.payload[:key].to_s }

    ActiveSupport::Notifications.subscribed(record, 'write_fragment.action_controller') do
      audience = :member
      login(member.email, 'SecureTest123!@#')
      get better_together.post_path(post_record, locale:)

      audience = :visitor
      logout
      get better_together.post_path(post_record, locale:)
    end

    member_key = "\"member:#{member.person.id}\""
    expect(written[:member]).to all(include(member_key))
    expect(written[:visitor]).to all(include('"outsiders"'))
  ensure
    ActionController::Base.perform_caching, ActionController::Base.cache_store = original
  end

  it 'shows another member the name and profile-less byline as before (AC-V9, AC-V17)' do
    viewer = platform_member('identity-viewer@example.test')
    login(viewer.email, 'SecureTest123!@#')

    get better_together.post_path(post_record, locale:)

    expect(Nokogiri::HTML(response.body).at_css('.comment').text).to include('Robin Example')
  end

  it 'keeps the picked choice after a refused save, and hides a name with the feature off (AC-V5)' do
    user = platform_member('identity-keeper@example.test')
    login(user.email, 'SecureTest123!@#')

    patch better_together.settings_profile_identity_path(locale:), params: { identity_disclosure: 'named' }
    expect(Nokogiri::HTML(response.body).at_css('#profile-identity-choice-named')['checked']).to be_present

    user.person.update_columns(identity_disclosure: 'named', anonymous_credits: true) # rubocop:disable Rails/SkipsModelValidations
    platform.update!(feature_gate_rollouts: {})
    patch better_together.settings_profile_identity_path(locale:), params: { identity_disclosure: 'anonymous' }

    expect(user.person.reload).to have_attributes(identity_disclosure: 'anonymous', anonymous_credits: true)
  end

  it 'gives a signed-in non-member a cache key of their own (AC-V19)' do
    outsider = create(:better_together_person)
    helper = Class.new(ActionView::Base) { include BetterTogether::PersonIdentityHelper }
    view = helper.empty
    view.define_singleton_method(:safe_current_person) { outsider }
    Current.platform = platform

    expect(view.identity_audience).to eq("outsider:#{outsider.id}")
  end

  it 'leaves a hidden author out of the posts filter for visitors (AC-V16, AC-V17)' do
    create(:better_together_post, privacy: 'public', published_at: 1.day.ago, author:)
    author.update_columns(anonymous_credits: true) # rubocop:disable Rails/SkipsModelValidations

    get better_together.posts_path(locale:)

    expect(response).to have_http_status(:ok)
    expect(Nokogiri::HTML(response.body).css('#posts-author-ids option').map(&:text).join).not_to include('Robin Example')
  end

  it 'broadcasts a live comment once for members and once for everyone else (AC-V17)' do
    Current.platform = platform
    sent = {}
    allow(Turbo::StreamsChannel).to receive(:broadcast_append_to) do |*streamables, **options|
      sent[streamables.include?(:members)] = options[:html]
    end

    create(:comment, commentable: post_record, creator: author, content: 'A live remark')

    expect(sent[true]).to include('Robin Example')
    expect(sent[false]).not_to include('Robin Example', author.id)
  end

  it 'refuses identity changes while public profiles are off (AC-V8)' do
    user = create(:better_together_user, :confirmed, password: 'SecureTest123!@#')
    platform.update!(feature_gate_rollouts: {})
    login(user.email, 'SecureTest123!@#')

    patch better_together.settings_profile_identity_path(locale:),
          params: { identity_disclosure: 'named', accept_identity_agreement: '1' }

    expect(response).to have_http_status(:forbidden)
    expect(user.person.reload).to be_identity_disclosure_anonymous
  end

  it 'saves the choice to be named only with the agreement (AC-V3, AC-V14)' do
    user = create(:better_together_user, :confirmed, password: 'SecureTest123!@#')
    login(user.email, 'SecureTest123!@#')

    patch better_together.settings_profile_identity_path(locale:), params: { identity_disclosure: 'named' }
    expect(response).to have_http_status(:unprocessable_content)

    patch better_together.settings_profile_identity_path(locale:),
          params: { identity_disclosure: 'named', accept_identity_agreement: '1' }
    expect(user.person.reload).to be_identity_disclosure_named
  end
end
