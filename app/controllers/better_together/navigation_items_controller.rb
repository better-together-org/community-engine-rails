# frozen_string_literal: true

# app/controllers/better_together/navigation_items_controller.rb

module BetterTogether
  # Responds to requests for navigation items
  class NavigationItemsController < FriendlyResourceController # rubocop:todo Metrics/ClassLength
    # Must run before ResourceController's own `before_action :set_resource_instance,
    # only: %i[show edit update destroy ics]` (registered in the grandparent class,
    # so it fires before any plain `before_action` declared here) and before
    # FriendlyResourceController's `before_action :set_metric_viewable, only: :show`.
    # Both of those end up calling (overridden) #set_resource_instance, which builds
    # resource_collection as `NavigationItem.where(navigation_area: @navigation_area)`
    # — if @navigation_area isn't set yet, that scopes to no navigation_area at all,
    # so the item is never found and #show/#update/#destroy 404 unconditionally.
    prepend_before_action :navigation_area
    before_action :set_pages, only: %i[new edit create update]
    before_action :navigation_item, only: %i[show edit update destroy]

    helper_method :available_parent_items

    def index
      authorize resource_class
      @navigation_items =
        policy_scope(tree_collection)
    end

    def show
      authorize @navigation_item
      @navigation_items = resource_collection.where(id: @navigation_item.id)
      render 'better_together/navigation_areas/show'
    end

    def new
      @navigation_item = new_navigation_item
      authorize @navigation_item
    end

    def edit
      authorize @navigation_item
    end

    def create # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
      @navigation_item = new_navigation_item
      @navigation_item.assign_attributes(navigation_item_params)
      authorize @navigation_item
      respond_to do |format|
        if @navigation_item.save
          flash.now[:notice] = 'Navigation item was successfully created.'
          format.html do
            redirect_to @navigation_area, only_path: true,
                                          notice: 'Navigation item was successfully created.'
          end
          format.turbo_stream { render :create }
        else
          format.html { render :new, status: :unprocessable_content }
          format.turbo_stream do
            render turbo_stream: [
              turbo_stream.update('form_errors', partial: 'layouts/better_together/errors',
                                                 locals: { object: @navigation_item }),
              turbo_stream.update('navigation_item_form', partial: 'better_together/navigation_items/form',
                                                          locals: { navigation_item: @navigation_item,
                                                                    navigation_area: @navigation_area })
            ]
          end
        end
      end
    end

    def update # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
      authorize @navigation_item

      respond_to do |format|
        if @navigation_item.update(navigation_item_params)
          flash[:notice] = t('navigation_item.updated')
          format.html { redirect_to @navigation_area, notice: t('navigation_item.updated') }
          format.turbo_stream do
            redirect_to @navigation_area, only_path: true
          end
        else
          flash.now[:alert] = t('navigation_item.update_failed')
          format.html { render :edit, status: :unprocessable_content }
          format.turbo_stream do
            render turbo_stream: [
              turbo_stream.update('form_errors', partial: 'layouts/better_together/errors',
                                                 locals: { object: @navigation_item }),
              turbo_stream.update('navigation_item_form', partial: 'better_together/navigation_items/form',
                                                          # rubocop:todo-next Layout/LineLength
                                                          locals: { navigation_item: @navigation_item, navigation_area: @navigation_area })
            ]
          end
        end
      end
    end

    def destroy
      authorize @navigation_item
      @navigation_item.destroy
      flash.now[:notice] = 'Navigation item was successfully destroyed.'

      respond_to do |format|
        format.html do
          redirect_to navigation_area_navigation_items_url(@navigation_area),
                      notice: 'Navigation item was successfully destroyed.'
        end
        format.turbo_stream { render :destroy }
      end
    end

    private

    def available_parent_items
      BetterTogether::NavigationItem.where.not(id: @navigation_item.id).includes(
        :string_translations,
        linkable: [:string_translations]
      )
    end

    def parent_id_param
      params[:parent_id]
    end

    def new_navigation_item
      @navigation_area.navigation_items.new do |item|
        item.parent_id = parent_id_param if parent_id_param.present?
      end
    end

    def set_pages
      @pages = ::BetterTogether::Page.all.includes(
        :string_translations
      )
    end

    def navigation_area
      # Must pass collection: explicitly — the default find_by_translatable scoping
      # (resource_collection) is this controller's own NavigationItem collection,
      # which requires @navigation_area to already be set (via navigation_area: @navigation_area
      # in resource_collection below). Using it here to look up the NavigationArea itself
      # would be circular and never match, since navigation_area_id ids don't match
      # navigation_item ids.
      areas = policy_scope(::BetterTogether::NavigationArea)
      @navigation_area ||= find_by_translatable(
        translatable_type: ::BetterTogether::NavigationArea.name,
        friendly_id: params[:navigation_area_id],
        collection: areas
      ) || navigation_area_by_id(areas)
      raise ActiveRecord::RecordNotFound, 'navigation area not found' unless @navigation_area

      @navigation_area
    end

    # Links built from a record id (rather than its slug) still resolve.
    def navigation_area_by_id(areas)
      id = params[:navigation_area_id].to_s
      return unless id.match?(/\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/)

      areas.find_by(id:)
    end

    def navigation_item
      @navigation_item = set_resource_instance
    end

    def navigation_item_params
      permitted = params.require(:navigation_item).permit(*resource_class.permitted_attributes)
      return permitted unless permitted[:privacy] == 'public'

      # The form hides and disables the permission fields for a public item, so clear what was stored.
      permitted.merge(permission_identifier: nil, visibility_strategy: 'authenticated')
    end

    def resource_class
      ::BetterTogether::NavigationItem
    end

    # Every item in the area, at any depth. Member actions (show, edit, update, destroy)
    # look the record up here, so child items such as the billing links can be edited.
    def resource_collection
      resource_class.where(navigation_area: @navigation_area)
                    .includes(:navigation_area, :string_translations, linkable: [:string_translations])
    end

    # Top-level items with their children preloaded, for the index tree.
    def tree_collection # rubocop:todo Metrics/MethodLength
      resource_collection.top_level
                         .includes(
                           children: [
                             :navigation_area,
                             :string_translations,
                             { linkable: [:string_translations],
                               children: [
                                 :navigation_area,
                                 :string_translations,
                                 { linkable: [:string_translations],
                                   children: [
                                     :navigation_area,
                                     :string_translations,
                                     { linkable: [:string_translations] }
                                   ] }
                               ] }
                           ]
                         )
    end
  end
end
