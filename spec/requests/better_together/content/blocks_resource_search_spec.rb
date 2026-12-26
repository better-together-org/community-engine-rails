# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Content Blocks Resource Search' do
  describe 'GET /content/blocks/resource_search' do
    # :as_platform_manager is scoped to just the contexts that need it (rather than
    # tagged on the top-level describe) because RSpec example metadata is inherited
    # from parent groups and merged, not overridden — a nested `:as_user`/`:no_auth`
    # context can't unset a truthy :as_platform_manager set higher up. Tagging the
    # whole file would make every example (including "not authenticated" and "not
    # authorized" below) authenticate as a platform manager regardless of its own tag.
    context 'with valid resource_class', :as_platform_manager do
      it 'returns policy-scoped communities' do
        community = create(:better_together_community, name: 'Test Community', privacy: :public)
        get better_together.resource_search_content_blocks_path(
          resource_class: 'BetterTogether::Community',
          locale: I18n.default_locale
        )

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json).to be_an(Array)
        expect(json.first).to include('value', 'text')
        expect(json.map { |r| r['value'] }).to include(community.id.to_s)
      end

      it 'lists image blocks by caption for the gallery picker' do
        image = create(:better_together_content_image, privacy: 'public', caption: 'Picker caption')
        image.media.attach(io: File.open(BetterTogether::Engine.root.join('app/assets/images/better_together/unsplash-community-1.jpeg')),
                           filename: 'a.jpg', content_type: 'image/jpeg')
        get better_together.resource_search_content_blocks_path(
          resource_class: 'BetterTogether::Content::Image', locale: I18n.default_locale
        )

        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to include('value' => image.id.to_s, 'text' => 'Picker caption')
      end

      it 'filters by search term' do
        create(:better_together_community, name: 'Matching Community', privacy: :public)
        create(:better_together_community, name: 'Other Community', privacy: :public)
        get better_together.resource_search_content_blocks_path(
          resource_class: 'BetterTogether::Community',
          search: 'Matching',
          locale: I18n.default_locale
        )

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.map { |r| r['text'] }).to all(include('Matching'))
      end
    end

    context 'with invalid resource_class', :as_platform_manager do
      it 'returns empty array and unprocessable_content status' do
        get better_together.resource_search_content_blocks_path(
          resource_class: 'NonExistentClass',
          locale: I18n.default_locale
        )

        expect(response).to have_http_status(:unprocessable_content)
        json = JSON.parse(response.body)
        expect(json).to eq([])
      end
    end

    context 'when not authenticated', :no_auth do
      it 'requires authentication' do
        # This route lives under config/routes.rb's
        # `authenticated :user, ->(u) { u.permitted_to?('manage_platform') }` scope,
        # which gates at the routing layer: the route simply doesn't match unless
        # the visitor is signed in AND a platform manager, so an unauthenticated
        # request 404s rather than redirecting to sign-in (there's no controller
        # action to redirect from). Same convention as
        # spec/requests/better_together/navigation_areas_controller_spec.rb, which
        # is nested under the identical route scope.
        get better_together.resource_search_content_blocks_path(
          resource_class: 'BetterTogether::Community',
          locale: I18n.default_locale
        )

        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when signed in without any writing role', :as_user do
      it 'is refused' do
        get better_together.resource_search_content_blocks_path(
          resource_class: 'BetterTogether::Person', locale: I18n.default_locale
        )

        expect(response).not_to have_http_status(:ok)
      end
    end

    context 'when credited as an editor of a page', :as_user do
      let(:editor) { BetterTogether::User.find_by(email: 'user@example.test').person }
      let!(:visible_person) { create(:better_together_person, name: 'Visible Writer', privacy: 'public') }
      let!(:hidden_person) { create(:better_together_person, name: 'Hidden Writer', privacy: 'private') }

      before { BetterTogether::Authorship.create!(authorable: create(:better_together_page), author: editor, role: 'editor') }

      it 'searches people, returning only those the editor may view (AC-P6, AC-P10)' do
        get better_together.resource_search_content_blocks_path(
          resource_class: 'BetterTogether::Person', search: 'Writer', locale: I18n.default_locale
        )

        expect(response).to have_http_status(:ok)
        values = JSON.parse(response.body).pluck('value')
        expect(values).to include(visible_person.id)
        expect(values).not_to include(hidden_person.id)
      end

      it "lets a sub-community's content manager search for people" do
        manager = create(:better_together_user, :confirmed)
        community = create(:better_together_community, platform: BetterTogether::Platform.find_by(host: true))
        BetterTogether::PersonCommunityMembership.create!(
          joinable: community, member: manager.person, status: 'active',
          role: BetterTogether::Role.find_default('community_organizer', platform: community.platform)
        )
        logout
        login(manager.email, manager.password)

        get better_together.resource_search_content_blocks_path(
          resource_class: 'BetterTogether::Person', locale: I18n.default_locale
        )

        expect(response).to have_http_status(:ok)
      end

      it "refuses someone who only manages another platform's community" do
        other = create(:better_together_platform)
        community = create(:better_together_community, platform: other)
        manager = create(:better_together_user, :confirmed)
        BetterTogether::PersonCommunityMembership.create!(
          joinable: community, member: manager.person, status: 'active',
          role: BetterTogether::Role.find_default('community_organizer', platform: other)
        )
        logout
        login(manager.email, manager.password)

        get better_together.resource_search_content_blocks_path(
          resource_class: 'BetterTogether::Person', locale: I18n.default_locale
        )

        expect(response).not_to have_http_status(:ok)
      end

      it 'does not search image blocks, whose pages the editor may not be able to open' do
        get better_together.resource_search_content_blocks_path(
          resource_class: 'BetterTogether::Content::Image', locale: I18n.default_locale
        )

        expect(response).not_to have_http_status(:ok)
      end

      it 'lists people by name before anything is typed' do
        create(:better_together_person, name: 'Aaron First', privacy: 'public')

        get better_together.resource_search_content_blocks_path(
          resource_class: 'BetterTogether::Person', locale: I18n.default_locale
        )

        names = JSON.parse(response.body).pluck('text').map { |text| text.split(' - ').first }
        expect(names.index('Aaron First')).to be < names.index('Visible Writer')
      end

      it 'labels a person found by handle with their name' do
        get better_together.resource_search_content_blocks_path(
          resource_class: 'BetterTogether::Person', search: visible_person.identifier, locale: I18n.default_locale
        )

        expect(JSON.parse(response.body).pluck('text')).to include(a_string_including('Visible Writer'))
      end
    end
  end
end
