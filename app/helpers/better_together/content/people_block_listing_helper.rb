# frozen_string_literal: true

module BetterTogether
  module Content
    # Which people a people block lists, and in what order. Relies on BlocksHelper#resource_block_collection.
    module PeopleBlockListingHelper
      def people_block_collection(block)
        resource_block_collection(block, BetterTogether::Person, extra_scope: lambda { |scope|
          scope = scope.where(id: credited_person_ids) if block.contributors_only?
          block.people_order == 'name' ? scope.reorder(person_name_order, :id) : scope.order(created_at: :desc)
        })
      end

      private

      # Only credits on pages and posts this viewer can open, so a list never reveals work on a hidden one.
      def credited_person_ids
        credits = BetterTogether::Authorship.where(author_type: 'BetterTogether::Person')
        [BetterTogether::Page, BetterTogether::Post].map do |model|
          visible = policy_scope(model).except(:includes, :preload, :eager_load, :order).reselect(model.arel_table[:id])
          credits.where(authorable_type: model.name, authorable_id: visible)
        end.reduce(:or).select(:author_id)
      end

      # The name in the current language, or in any other language when it has not been translated.
      def person_name_order
        names = Mobility::Backends::ActiveRecord::KeyValue::StringTranslation.arel_table
        Arel::Nodes::Grouping.new(person_name_query(names).ast).asc
      end

      def person_name_query(names)
        current_first = Arel::Nodes::Case.new.when(names[:locale].eq(I18n.locale.to_s)).then(0).else(1)
        names.project(names[:value]).where(person_name_row(names)).order(current_first, names[:locale]).take(1)
      end

      def person_name_row(names)
        names[:translatable_id].eq(BetterTogether::Person.arel_table[:id])
                               .and(names[:translatable_type].eq(BetterTogether::Person.name))
                               .and(names[:key].eq('name'))
      end
    end
  end
end
