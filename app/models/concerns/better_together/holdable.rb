# frozen_string_literal: true

module BetterTogether
  # Member-posted records that a severe monitoring match holds out of view. While held, only the
  # writer sees one in the ordinary way; reviewers read its flagged text through the safety case.
  module Holdable
    extend ActiveSupport::Concern

    def self.writer_column(model)
      %w[creator_id sender_id].find { |column| model.column_names.include?(column) }
    end

    class_methods do
      # +relation+ without what is held, keeping what +except_author+ wrote.
      def without_held(relation = all, except_author: nil)
        held = BetterTogether::Report.holding.where(reportable_type: polymorphic_name).select(:reportable_id)
        column = BetterTogether::Holdable.writer_column(self)
        if except_author && column
          held = held.where.not(reportable_id: unscoped.where(column => except_author.id).select(:id))
        end
        relation.where.not(id: held)
      end
    end

    # One list per type rather than a query per record: the query cache answers the rest of a page or job,
    # and any write clears it.
    def held?
      persisted? &&
        BetterTogether::Report.holding.where(reportable_type: self.class.polymorphic_name).pluck(:reportable_id).include?(id)
    end

    def written_by?(person)
      column = BetterTogether::Holdable.writer_column(self.class)
      person.present? && column.present? && self[column] == person.id
    end

    def withheld_from?(person)
      held? && !written_by?(person)
    end
  end
end
