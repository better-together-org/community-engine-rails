# frozen_string_literal: true

module BetterTogether
  # Translation helpers for safety reporting and moderation interfaces.
  module SafetyHelper
    def safety_text(key, **)
      t("better_together.safety.#{key}", **)
    end

    # Names the reported record, and links to it only for a reviewer who may already view it.
    def safety_reported_record_link(report)
      record = report.reportable
      kind = record ? record.class.model_name.human : report.reportable_type.demodulize.titleize
      return kind unless record && policy(record).show?

      reported_record_page_link(record, kind)
    rescue NoMethodError
      kind # a reportable type with no page of its own
    end

    # A comment has no page of its own; it is shown on the record it was posted on.
    def reported_record_page_link(record, kind)
      return link_to(kind, polymorphic_path(record.commentable, anchor: record.anchor_id)) if record.is_a?(BetterTogether::Comment)

      link_to("#{kind}: #{content_actions_resource_name(record)}", polymorphic_path(record))
    end

    def safety_enum_label(scope, value)
      safety_text("#{scope}.#{value}", default: value.to_s.humanize)
    end

    def safety_enum_options(scope, values, include_any: false)
      options = values.map { |value| [safety_enum_label(scope, value), value] }
      include_any ? [[safety_text('shared.any'), nil]] + options : options
    end
  end
end
