# frozen_string_literal: true

module BetterTogether
  # Keeps the earlier text of a reported record on its safety cases before it is edited or deleted, so
  # withdrawing words does not destroy what a reviewer was asked to look at. Includers define evidence_text.
  module KeepsEvidence
    extend ActiveSupport::Concern

    included do
      before_update :keep_evidence_of_change
      before_destroy :keep_evidence_of_removal, prepend: true
    end

    private

    def keep_evidence_of_change
      keep_evidence(only_if_changed: true)
    end

    def keep_evidence_of_removal
      keep_evidence
    end

    # Words are only read once a report is known to exist.
    def keep_evidence(only_if_changed: false)
      reports = BetterTogether::Report.where(reportable_type: self.class.polymorphic_name, reportable_id: id)
      return if reports.empty?

      # A fresh copy still reads the stored words; translations and rich text are written after this callback.
      stored = self.class.unscoped.find(id).evidence_text
      return if stored.blank? || (only_if_changed && stored == evidence_text)

      reports.each { |report| report.safety_case&.keep_evidence!(stored) }
    end
  end
end
