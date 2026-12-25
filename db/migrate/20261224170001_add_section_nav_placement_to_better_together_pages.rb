# frozen_string_literal: true

# Where a page's section menu sits: beside the content, or as a band above the breadcrumbs.
class AddSectionNavPlacementToBetterTogetherPages < ActiveRecord::Migration[7.2]
  def change
    return if column_exists?(:better_together_pages, :section_nav_placement)

    add_column :better_together_pages, :section_nav_placement, :string, limit: 10, default: 'side', null: false
  end
end
