# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'BetterTogether::NavigationItemsController', :as_platform_manager do
  let(:locale) { I18n.default_locale }
  let(:user) { create(:better_together_user, :confirmed, :platform_manager) }
  let(:regular_user) { create(:better_together_user, :confirmed) }
  let!(:navigation_area) { create(:better_together_navigation_area) }

  describe 'GET /:locale/.../navigation_areas/:navigation_area_id/navigation_items' do
    it 'returns ok for index' do
      get better_together.navigation_area_navigation_items_path(
        locale:,
        navigation_area_id: navigation_area.slug
      )

      expect(response).to have_http_status(:ok)
    end

    it 'renders not found for signed-in non-managers on new' do
      sign_in regular_user

      get better_together.new_navigation_area_navigation_item_path(
        locale:,
        navigation_area_id: navigation_area.slug
      )

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'POST /:locale/.../navigation_areas/:navigation_area_id/navigation_items' do
    let(:params) do
      # Start with factory attributes, then adapt to permitted keys
      raw_attrs = attributes_for(:better_together_navigation_item)
      permitted = raw_attrs.slice(:url, :icon, :position, :visible, :item_type, :parent_id, :route_name)
      permitted[:privacy] = 'private'
      permitted[:visibility_strategy] = 'permission'
      permitted[:permission_identifier] = 'view_metrics_dashboard'
      # Use localized title key instead of :title; drop non-permitted keys (:slug, :id, :linkable_*)
      permitted["title_#{locale}"] = raw_attrs[:title]

      { navigation_item: permitted }
    end

    # rubocop:todo RSpec/MultipleExpectations
    it 'creates a navigation item and redirects (HTML), persisting permitted fields' do # rubocop:todo RSpec/MultipleExpectations
      # rubocop:enable RSpec/MultipleExpectations
      post better_together.navigation_area_navigation_items_path(
        locale:,
        navigation_area_id: navigation_area.slug
      ), params: params

      expect(response).to have_http_status(:found)
      follow_redirect!
      expect(response).to have_http_status(:ok)

      # Verify attributes were persisted via strong params
      created = BetterTogether::NavigationItem.order(:created_at).last
      expect(created).to be_present
      expect(created.navigation_area_id).to eq(navigation_area.id)
      expect(created.title(locale:)).to eq(params[:navigation_item]["title_#{locale}"])
      expect(created.url).to eq(params[:navigation_item][:url])
      expect(created.visible).to eq(params[:navigation_item][:visible])
      expect(created.item_type).to eq(params[:navigation_item][:item_type])
      expect(created.privacy).to eq(params[:navigation_item][:privacy])
      expect(created.visibility_strategy).to eq(params[:navigation_item][:visibility_strategy])
      expect(created.permission_identifier).to eq(params[:navigation_item][:permission_identifier])
    end

    it 'renders errors on invalid params' do
      post better_together.navigation_area_navigation_items_path(
        locale:,
        navigation_area_id: navigation_area.slug
      ), params: { navigation_item: { "title_#{locale}": '' } }

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe 'GET/PUT/DELETE on a navigation item' do
    let!(:item) { create(:better_together_navigation_item, navigation_area: navigation_area, protected: false) }

    it 'shows the item' do
      get better_together.navigation_area_navigation_item_path(locale:, navigation_area_id: navigation_area.slug,
                                                               id: item.slug)
      expect(response).to have_http_status(:ok)
    end

    # rubocop:todo RSpec/MultipleExpectations
    it 'updates with valid params then redirects and applies changes' do # rubocop:todo RSpec/MultipleExpectations
      # rubocop:enable RSpec/MultipleExpectations
      put better_together.navigation_area_navigation_item_path(
        locale:,
        navigation_area_id: navigation_area.slug,
        id: item.slug
      ), params: { navigation_item: { "title_#{locale}": 'Updated Title' } }

      expect(response).to have_http_status(:found)
      follow_redirect!
      expect(response).to have_http_status(:ok)

      expect(item.reload.title(locale:)).to eq('Updated Title')
    end

    it 'renders edit on invalid params (422)' do
      put better_together.navigation_area_navigation_item_path(
        locale:,
        navigation_area_id: navigation_area.slug,
        id: item.slug
      ), params: { navigation_item: { "title_#{locale}": '' } }

      expect(response).to have_http_status(:unprocessable_content)
    end

    it 'renders not found for signed-in non-managers on edit' do
      sign_in regular_user

      get better_together.edit_navigation_area_navigation_item_path(
        locale:,
        navigation_area_id: navigation_area.slug,
        id: item.slug
      )

      expect(response).to have_http_status(:not_found)
    end

    # rubocop:todo RSpec/MultipleExpectations
    it 'destroys and redirects' do # rubocop:todo RSpec/MultipleExpectations
      # rubocop:enable RSpec/MultipleExpectations
      delete better_together.navigation_area_navigation_item_path(
        locale:,
        navigation_area_id: navigation_area.slug,
        id: item.slug
      )
      expect(response).to have_http_status(:found)
      follow_redirect!
      expect(response).to have_http_status(:ok)
    end

    it 'keeps protected navigation items from being destroyed', :aggregate_failures do
      protected_item = create(:better_together_navigation_item,
                              navigation_area: navigation_area,
                              protected: true)

      delete better_together.navigation_area_navigation_item_path(
        locale:,
        navigation_area_id: navigation_area.slug,
        id: protected_item.slug
      )

      expect(response).to have_http_status(:not_found)
      expect(BetterTogether::NavigationItem.exists?(protected_item.id)).to be(true)
    end
  end

  # rubocop:todo RSpec/MultipleExpectations
  it 'clears a stored permission when a gated item is made public' do # rubocop:todo RSpec/MultipleExpectations
    item = create(:better_together_navigation_item, navigation_area:, protected: false, privacy: 'private',
                                                    visibility_strategy: 'permission',
                                                    permission_identifier: 'view_metrics_dashboard')

    grant_content_publishing_agreement(BetterTogether::User.find_by!(email: 'manager@example.test').person)

    patch better_together.navigation_area_navigation_item_path(
      locale:, navigation_area_id: navigation_area.slug, id: item.slug
    ), params: { navigation_item: { privacy: 'public' } }

    expect(response).to have_http_status(:see_other).or have_http_status(:found)
    expect(item.reload.permission_identifier).to be_blank
  end

  describe 'child navigation items' do
    let!(:parent_item) { create(:better_together_navigation_item, navigation_area:, protected: false) }
    let!(:child_item) do
      create(:better_together_navigation_item, navigation_area:, parent: parent_item, protected: false)
    end

    it 'opens the edit form for a child item' do
      get better_together.edit_navigation_area_navigation_item_path(
        locale:, navigation_area_id: navigation_area.slug, id: child_item.slug
      )

      expect(response).to have_http_status(:ok)
    end

    it 'saves a route name on a child item and keeps it editable', :aggregate_failures do
      put better_together.navigation_area_navigation_item_path(
        locale:, navigation_area_id: navigation_area.slug, id: child_item.slug
      ), params: { navigation_item: { route_name: 'billing_plans_url' } }

      expect(response).to have_http_status(:found)
      expect(child_item.reload.route_name).to eq('billing_plans_url')

      get better_together.edit_navigation_area_navigation_item_path(
        locale:, navigation_area_id: navigation_area.slug, id: child_item.slug
      )
      expect(response).to have_http_status(:ok)
    end

    it 'lists items when the area is addressed by id' do
      get better_together.navigation_area_navigation_items_path(locale:, navigation_area_id: navigation_area.id)

      expect(response).to have_http_status(:ok)
    end

    it 'renders not found for an unknown navigation area' do
      get better_together.navigation_area_navigation_items_path(locale:, navigation_area_id: 'no-such-area')

      expect(response).to have_http_status(:not_found)
    end
  end
end
