# frozen_string_literal: true

module BetterTogether
  # Options for forms that link a record to a page.
  module PagePickerHelper
    # The pages the viewer may see, plus the one already linked so that saving the form does not drop it.
    def page_picker_options(visible_pages, selected_id)
      visible = visible_pages.except(:includes, :preload, :eager_load, :order)
                             .reselect(BetterTogether::Page.arel_table[:id])

      BetterTogether::Page.where(id: visible)
                          .or(BetterTogether::Page.where(id: selected_id))
                          .i18n.order(:title)
    end
  end
end
