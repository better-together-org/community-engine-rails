# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'BetterTogether::CommunitiesController' do
  let(:locale) { I18n.default_locale }
  let(:platform_manager) { BetterTogether::User.find_by(email: 'manager@example.test') }
  let(:regular_user) { BetterTogether::User.find_by(email: 'user@example.test') }

  describe 'GET /:locale/c (index)' do
    let!(:public_community) do
      create(:better_together_community,
             name: 'Public Community',
             privacy: 'public',
             creator: platform_manager.person)
    end

    let!(:private_community) do
      create(:better_together_community,
             name: 'Private Community',
             privacy: 'private',
             creator: platform_manager.person)
    end

    it 'renders the index page successfully', :as_platform_manager do
      get better_together.communities_path(locale:)
      expect(response).to have_http_status(:ok)
    end

    it 'displays communities in the list', :as_platform_manager do
      get better_together.communities_path(locale:)
      expect_html_contents('Public Community', 'Private Community')
    end

    it 'generates slug-based URLs for community links', :as_platform_manager do
      get better_together.communities_path(locale:)
      # URLs should use slugs, not UUIDs (check href attributes, not id attributes)
      expect(response.body).to include("/#{locale}/c/#{public_community.slug}")
      # Check that UUID doesn't appear in href links (it's okay in id attributes for dom_id)
      expect(response.body).not_to match(/href="[^"]*#{Regexp.escape(public_community.id)}/)
    end

    it 'includes a link to create new community for platform managers', :as_platform_manager do
      get better_together.communities_path(locale:)
      expect(response.body).to include(better_together.new_community_path(locale:))
    end

    context 'when user is not authenticated', :unauthenticated do
      it 'allows access to index' do
        get better_together.communities_path(locale:)
        expect(response).to have_http_status(:ok)
      end

      it 'shows only public communities' do
        get better_together.communities_path(locale:)
        expect_html_content('Public Community')
        expect_no_html_content('Private Community')
      end
    end

    context 'as regular user', :as_user do
      it 'renders index for authenticated users' do
        get better_together.communities_path(locale:)
        expect(response).to have_http_status(:ok)
      end

      it 'shows only public communities and member communities' do
        # Create a private community where user is a member
        member_community = create(:better_together_community,
                                  name: 'Member Community',
                                  privacy: 'private',
                                  creator: platform_manager.person)
        create(:better_together_person_community_membership,
               member: regular_user.person,
               joinable: member_community)

        # Create a private community where user is the creator
        create(:better_together_community,
               name: 'Creator Community',
               privacy: 'private',
               creator: regular_user.person)

        # Create a private community where user has no access
        create(:better_together_community,
               name: 'Inaccessible Community',
               privacy: 'private',
               creator: platform_manager.person)

        get better_together.communities_path(locale:)

        # Should see public community
        expect_html_content('Public Community')
        # Should see member community
        expect_html_content('Member Community')
        # Should see creator community
        expect_html_content('Creator Community')
        # Should NOT see inaccessible community
        expect_no_html_content('Inaccessible Community')
      end
    end
  end

  describe 'GET /:locale/c/:slug (show)', :as_platform_manager do
    let(:community) do
      create(:better_together_community,
             name: 'Test Community',
             privacy: 'public',
             creator: platform_manager.person)
    end
    let!(:community_post) do
      create(
        :better_together_post,
        title: 'Community Post Title',
        community: community,
        platform: BetterTogether::Platform.find_by(host: true),
        privacy: 'public',
        published_at: 1.day.ago
      )
    end

    it 'renders show page using slug' do
      get better_together.community_path(locale:, id: community.slug)
      expect(response).to have_http_status(:ok)
    end

    it 'displays community name' do
      get better_together.community_path(locale:, id: community.slug)
      expect_html_content('Test Community')
    end

    it 'renders the posts tab with a frame for the community posts', :aggregate_failures do
      get better_together.community_path(locale:, id: community.slug)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('id="community-posts"')
    end

    it 'lists the community posts in the posts frame' do
      get better_together.posts_path(locale:, community_id: community.slug),
          headers: { 'Turbo-Frame' => 'community-posts' }

      expect_html_content('Community Post Title')
    end

    it 'finds community by slug across locales' do
      # The FriendlyResourceController should find by slug
      get better_together.community_path(locale:, id: community.slug)
      expect(response).to have_http_status(:ok)
      expect(assigns(:community)).to eq(community)
    end

    it 'shows a membership review shortcut for reviewers' do
      create(:better_together_joatu_membership_request, target: community, requestor_name: 'Taylor Reviewer')

      get better_together.community_path(locale:, id: community.slug)

      expect(response.body).to include('Membership request review')
      expect(response.body).to include(better_together.community_membership_requests_path(community, locale: locale))
    end
  end

  describe 'GET /:locale/c/:slug (show) membership review access', :as_user do
    let(:community_manager_role) do
      BetterTogether::Role.find_by(identifier: 'community_organizer',
                                   resource_type: 'BetterTogether::Community') ||
        create(:better_together_role,
               identifier: 'community_organizer',
               name: 'Community Manager',
               resource_type: 'BetterTogether::Community')
    end
    let(:community) do
      create(:better_together_community,
             name: 'Managed Community',
             privacy: 'public',
             creator: platform_manager.person)
    end

    before do
      create(:better_together_person_community_membership,
             :active,
             member: regular_user.person,
             joinable: community,
             role: community_manager_role)
      create(:better_together_joatu_membership_request, target: community, requestor_name: 'Pat Applicant')
    end

    it 'shows the review shortcut to community managers' do
      get better_together.community_path(locale:, id: community.slug)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('Membership request review')
      expect(response.body).to include(better_together.community_membership_requests_path(community, locale: locale))
    end
  end

  describe 'GET /:locale/c/:slug (show) - access control' do
    let(:community) do
      create(:better_together_community,
             name: 'Test Community',
             privacy: 'public',
             creator: platform_manager.person)
    end

    context 'with public community', :unauthenticated do
      it 'allows unauthenticated access to public communities' do
        get better_together.community_path(locale:, id: community.slug)
        expect(response).to have_http_status(:ok)
      end
    end

    context 'with private community', :unauthenticated do
      let(:private_community) do
        create(:better_together_community,
               name: 'Private Community',
               privacy: 'private',
               creator: platform_manager.person)
      end

      it 'redirects to sign in for private communities' do
        get better_together.community_path(locale:, id: private_community.slug)
        expect(response).to redirect_to(better_together.new_user_session_path(locale:))
      end
    end

    context 'with private community as member', :as_user do
      let(:private_community) do
        create(:better_together_community,
               name: 'Members Only Community',
               privacy: 'private',
               creator: platform_manager.person)
      end

      it 'allows access when user is a member' do
        # Add regular_user as a member
        member_role = BetterTogether::Role.find_by(identifier: 'community_member')
        create(:better_together_person_community_membership,
               member: regular_user.person,
               joinable: private_community,
               role: member_role)

        get better_together.community_path(locale:, id: private_community.slug)
        expect(response).to have_http_status(:ok)
      end

      it 'denies access when user is not a member' do
        get better_together.community_path(locale:, id: private_community.slug)
        # Authenticated users without permission are redirected (not shown 403)
        expect(response).to have_http_status(:found)
        expect(flash[:error]).to be_present
      end
    end

    context 'with private community as creator', :as_user do
      let(:private_community) do
        create(:better_together_community,
               name: 'Creator Community',
               privacy: 'private',
               creator: regular_user.person)
      end

      it 'allows access when user is the creator' do
        get better_together.community_path(locale:, id: private_community.slug)
        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe 'GET /:locale/c/new', :as_platform_manager do
    it 'renders new community form' do
      get better_together.new_community_path(locale:)
      expect(response).to have_http_status(:ok)
    end

    it 'authorizes community creation' do
      get better_together.new_community_path(locale:)
      expect(assigns(:community)).to be_a_new(BetterTogether::Community)
    end
  end

  describe 'POST /:locale/c', :as_platform_manager do
    let!(:content_publishing_agreement) do
      BetterTogether::Agreement.find_or_create_by!(identifier: BetterTogether::PublicVisibilityGate::AGREEMENT_IDENTIFIER)
    end
    let(:community_name) { "New Community #{SecureRandom.hex(4)}" }
    let(:valid_params) do
      {
        community: {
          name_en: community_name,
          description_en: 'A new test community',
          privacy: 'public'
        }
      }
    end

    before do
      BetterTogether::AgreementParticipant.find_or_create_by!(
        participant: platform_manager.person,
        agreement: content_publishing_agreement
      ) do |participant|
        participant.person = platform_manager.person
        participant.accepted_at = Time.current
      end
    end

    it 'creates a new community' do
      expect do
        post better_together.communities_path(locale:), params: valid_params
      end.to change(BetterTogether::Community, :count).by(1)
    end

    it 'redirects to the new community' do
      expect do
        post better_together.communities_path(locale:), params: valid_params
      end.to change(BetterTogether::Community, :count).by(1)

      expect(response).to have_http_status(:found)
      # Extract identifier from redirect location (format: /locale/c/{identifier})
      identifier = response.location.match(%r{/c/([^/?]+)})[1]
      community = BetterTogether::Community.find_by(identifier:)
      expect(community).to be_present
      expect(community.name).to eq(community_name)
    end

    it 'generates identifier automatically' do
      post better_together.communities_path(locale:), params: valid_params
      # Extract identifier from redirect location
      identifier = response.location.match(%r{/c/([^/?]+)})[1]
      community = BetterTogether::Community.find_by(identifier:)
      expect(community).to be_present
      # Identifier is auto-generated and follows a specific pattern
      expect(community.identifier).to match(/^[a-z0-9-]+$/)
      expect(community.identifier).to eq(identifier)
    end

    it 'defaults new communities to invitation-only with membership requests closed' do
      post better_together.communities_path(locale:), params: valid_params

      identifier = response.location.match(%r{/c/([^/?]+)})[1]
      community = BetterTogether::Community.find_by!(identifier:)

      expect(community.requires_invitation).to be(true)
      expect(community.allow_membership_requests).to be(false)
    end

    it 'renders new when create params are invalid', :aggregate_failures do
      expect do
        post better_together.communities_path(locale:), params: {
          community: {
            name_en: '',
            description_en: '',
            privacy: 'public'
          }
        }
      end.not_to change(BetterTogether::Community, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe 'GET /:locale/c/:slug/edit', :as_platform_manager do
    let(:community) do
      create(:better_together_community,
             name: 'Edit Test',
             privacy: 'public',
             creator: platform_manager.person)
    end

    it 'renders edit form using slug' do
      get better_together.edit_community_path(locale:, id: community.slug)
      expect(response).to have_http_status(:ok)
    end

    it 'uses proxied attachment URLs for existing image previews' do
      community.profile_image.attach(
        io: StringIO.new('<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"></svg>'),
        filename: 'community-profile.svg',
        content_type: 'image/svg+xml'
      )
      community.cover_image.attach(
        io: StringIO.new('<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"></svg>'),
        filename: 'community-cover.svg',
        content_type: 'image/svg+xml'
      )
      community.logo.attach(
        io: StringIO.new('<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"></svg>'),
        filename: 'community-logo.svg',
        content_type: 'image/svg+xml'
      )

      get better_together.edit_community_path(locale:, id: community.slug)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(Rails.application.routes.url_helpers.rails_storage_proxy_path(community.profile_image, only_path: true))
      expect(response.body).to include(Rails.application.routes.url_helpers.rails_storage_proxy_path(community.cover_image, only_path: true))
      expect(response.body).to include(Rails.application.routes.url_helpers.rails_storage_proxy_path(community.logo, only_path: true))
    end

    it 'renders the community contributor display setting on edit' do
      get better_together.edit_community_path(locale:, id: community.slug)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('community[contributors_display_visibility]')
    end
  end

  describe 'PATCH /:locale/c/:slug', :as_platform_manager do
    let!(:content_publishing_agreement) do
      BetterTogether::Agreement.find_or_create_by!(identifier: BetterTogether::PublicVisibilityGate::AGREEMENT_IDENTIFIER)
    end
    let(:community) do
      create(:better_together_community,
             name: 'Original Name',
             privacy: 'public',
             creator: platform_manager.person)
    end

    let(:update_params) do
      {
        community: {
          name_en: 'Updated Name',
          privacy: 'public'
        }
      }
    end

    before do
      BetterTogether::AgreementParticipant.find_or_create_by!(
        participant: platform_manager.person,
        agreement: content_publishing_agreement
      ) do |participant|
        participant.person = platform_manager.person
        participant.accepted_at = Time.current
      end
    end

    it 'updates the community using slug' do
      patch better_together.community_path(locale:, id: community.slug), params: update_params
      community.reload
      expect(community.name).to eq('Updated Name')
      expect(community.privacy).to eq('public')
    end

    it 'redirects to edit page' do
      patch better_together.community_path(locale:, id: community.slug), params: update_params
      expect(response).to have_http_status(:found)
    end

    it 'does not update slug when only name changes' do
      original_slug = community.slug
      patch better_together.community_path(locale:, id: community.slug), params: update_params
      community.reload
      expect(community.slug).to eq(original_slug)
      expect(community.name).to eq('Updated Name')
    end

    it 'persists the community contributor display setting' do
      patch better_together.community_path(locale:, id: community.slug), params: {
        community: {
          name_en: 'Updated Name',
          contributors_display_visibility: 'off'
        }
      }

      expect(response).to have_http_status(:found)
      expect(community.reload.contributors_display_visibility).to eq('off')
    end

    it 'updates slug when explicitly set' do
      custom_slug = "custom-slug-#{SecureRandom.hex(4)}"
      params_with_slug = {
        community: {
          name_en: 'Updated Name',
          identifier: custom_slug
        }
      }
      patch better_together.community_path(locale:, id: community.slug), params: params_with_slug
      community.reload
      expect(community.slug).to eq(custom_slug)
    end

    it 'renders new when update params are invalid', :aggregate_failures do
      patch better_together.community_path(locale:, id: community.slug), params: {
        community: {
          name_en: '',
          privacy: 'public'
        }
      }

      expect(response).to have_http_status(:unprocessable_content)
      expect(community.reload.name).to eq('Original Name')
    end
  end

  describe 'DELETE /:locale/c/:slug', :as_platform_manager do
    let!(:community) do
      create(:better_together_community,
             name: 'Delete Test',
             creator: platform_manager.person)
    end

    it 'deletes the community using slug' do
      expect do
        delete better_together.community_path(locale:, id: community.slug)
      end.to change(BetterTogether::Community, :count).by(-1)
    end

    it 'redirects to communities index' do
      delete better_together.community_path(locale:, id: community.slug)
      expect(response).to redirect_to(better_together.communities_path(locale:))
    end

    it 'says why a community that still publishes was not deleted' do
      create(:better_together_publication, community:)

      expect do
        delete better_together.community_path(locale:, id: community.slug)
      end.not_to change(BetterTogether::Community, :count)
      expect(flash[:alert]).to be_present
      expect(flash[:notice]).not_to eq(I18n.t('flash.generic.destroyed', resource: I18n.t('resources.community')))
    end
  end

  describe 'GET /:locale/c/:slug (show) - member visibility' do
    let(:community) do
      create(:better_together_community,
             name: 'Test Community',
             privacy: 'public',
             creator: platform_manager.person)
    end

    let(:member_role) { BetterTogether::Role.find_by(identifier: 'community_member') }

    let!(:first_member) do
      person = create(:better_together_person, name: "First O'Brien")
      create(:better_together_person_community_membership,
             member: person,
             joinable: community,
             role: member_role)
      person
    end

    let!(:second_member) do
      person = create(:better_together_person, name: "Second O'Malley")
      create(:better_together_person_community_membership,
             member: person,
             joinable: community,
             role: member_role)
      person
    end

    context 'when user is not authenticated', :unauthenticated do
      it 'does not show members tab' do
        get better_together.community_path(locale:, id: community.slug)
        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include('members-tab')
      end

      it 'does not show members list' do
        get better_together.community_path(locale:, id: community.slug)
        expect(response.body).not_to include('members_list')
      end

      it 'does not display member names' do
        get better_together.community_path(locale:, id: community.slug)
        expect_no_html_contents(first_member.name, second_member.name) # Use HTML assertion helper
      end
    end

    context 'when user is authenticated but not a member', :as_user do
      it 'does not show members tab' do
        get better_together.community_path(locale:, id: community.slug)
        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include('members-tab')
      end

      it 'does not show members list' do
        get better_together.community_path(locale:, id: community.slug)
        expect(response.body).not_to include('members_list')
      end
    end

    context 'when user is a community member', :as_user do
      before do
        create(:better_together_person_community_membership,
               member: regular_user.person,
               joinable: community,
               role: member_role)
      end

      it 'shows members tab' do
        get better_together.community_path(locale:, id: community.slug)
        expect(response).to have_http_status(:ok)
        expect(response.body).to include('members-tab')
      end

      it 'shows members list' do
        get better_together.community_path(locale:, id: community.slug)
        expect(response.body).to include('members_list')
      end

      it 'displays member names' do
        get better_together.community_path(locale:, id: community.slug)
        expect_html_contents(first_member.name, second_member.name) # Use HTML assertion helper
      end
    end

    context 'when user is the community creator', :as_user do
      let(:community) do
        create(:better_together_community,
               name: 'Creator Community',
               privacy: 'public',
               creator: regular_user.person)
      end

      it 'shows members tab' do
        get better_together.community_path(locale:, id: community.slug)
        expect(response).to have_http_status(:ok)
        expect(response.body).to include('members-tab')
      end

      it 'shows members list' do
        get better_together.community_path(locale:, id: community.slug)
        expect(response.body).to include('members_list')
      end

      it 'displays member names' do
        get better_together.community_path(locale:, id: community.slug)
        expect_html_contents(first_member.name, second_member.name) # Use HTML assertion helper
      end
    end

    context 'when user is a platform manager', :as_platform_manager do
      it 'shows members tab' do
        get better_together.community_path(locale:, id: community.slug)
        expect(response).to have_http_status(:ok)
        expect(response.body).to include('members-tab')
      end

      it 'shows members list' do
        get better_together.community_path(locale:, id: community.slug)
        expect(response.body).to include('members_list')
      end

      it 'displays member names' do
        get better_together.community_path(locale:, id: community.slug)
        expect_html_contents(first_member.name, second_member.name) # Use HTML assertion helper
      end
    end
  end

  describe 'GET /:locale/c/:slug (show) - posts and events tabs' do
    let(:author) { create(:better_together_person) }
    let(:community) do
      create(:better_together_community, name: 'Event Test Community', privacy: 'public',
                                         creator: author)
    end

    let(:host_event) do
      lambda do |name, **attrs|
        create(:better_together_event, name:, creator: author, **attrs).tap do |event|
          create(:better_together_event_host, event:, host: community)
        end
      end
    end

    let!(:upcoming_event) { host_event.call('Upcoming Event', starts_at: 2.days.from_now, ends_at: 2.days.from_now + 1.hour) }
    let!(:draft_event) { host_event.call('Draft Event', status: 'draft') }
    let!(:other_event) do
      create(:better_together_event, name: 'Elsewhere Event', starts_at: 2.days.from_now,
                                     ends_at: 2.days.from_now + 1.hour, creator: author)
    end

    context 'when user is a platform manager', :as_platform_manager do
      it 'embeds the scoped indexes in lazy frames', :aggregate_failures do
        get better_together.community_path(locale:, id: community.slug)

        expect(response).to have_http_status(:ok)
        frames = Nokogiri::HTML(response.body).css('turbo-frame[loading="lazy"]')
        expect(frames.pluck('id')).to contain_exactly('community-posts', 'community-events')
        expect(frames.find { |f| f['id'] == 'community-events' }['src']).to include("community_id=#{community.slug}")
      end

      it 'no longer renders the events list in the page', :aggregate_failures do
        get better_together.community_path(locale:, id: community.slug)

        expect_no_html_content('Upcoming Event')
        expect(response.body).not_to include('upcoming_events_list')
      end

      it 'lists only the events the community hosts in its frame', :aggregate_failures do
        get better_together.events_path(locale:, community_id: community.slug),
            headers: { 'Turbo-Frame' => 'community-events' }

        expect_html_content('Upcoming Event')
        expect_no_html_content('Elsewhere Event')
        expect(response.body).to include('id="new-event-btn"')
      end
    end

    context 'when user is authenticated but cannot create events', :as_user do
      it 'does not list drafts or offer the new event button', :aggregate_failures do
        get better_together.events_path(locale:, community_id: community.slug),
            headers: { 'Turbo-Frame' => 'community-events' }

        expect_html_content('Upcoming Event')
        expect_no_html_content('Draft Event')
        expect(response.body).not_to include('new-event-btn')
      end
    end

    context 'when user is not authenticated', :unauthenticated do
      it 'lists the public events and no drafts', :aggregate_failures do
        get better_together.events_path(locale:, community_id: community.slug),
            headers: { 'Turbo-Frame' => 'community-events' }

        expect_html_content('Upcoming Event')
        expect_no_html_content('Draft Event')
      end
    end

    it 'shows the events tab without a request for the page lists' do
      get better_together.community_path(locale:, id: community.slug)

      expect(response.body).to include('events-tab')
    end
  end
end
