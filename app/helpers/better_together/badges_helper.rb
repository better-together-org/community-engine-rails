# frozen_string_literal: true

module BetterTogether
  # Helpers for Badges
  module BadgesHelper
    def categories_badge(entity, rounded: true, style: 'info')
      return unless entity.respond_to?(:categories) && entity.categories.any?

      safe_join(
        entity.categories.map { |category| create_badge(category.name, rounded: rounded, style: style) },
        ' '
      )
    end

    # Get the translated display value for a privacy setting
    def privacy_display_value(entity)
      return '' unless entity.respond_to?(:privacy) && entity.privacy.present?

      privacy_key = entity.privacy.to_s.downcase
      t("attributes.privacy_list.#{privacy_key}", default: entity.privacy.humanize.capitalize)
    end

    # Render a privacy badge for an entity.
    # By default, map known privacy values to sensible Bootstrap context classes.
    # Pass an explicit `style:` to force a fixed Bootstrap style instead of using the mapping.
    # rubocop:disable-next Metrics/MethodLength
    def privacy_badge(entity, rounded: true, style: nil)
      return unless entity.respond_to?(:privacy) && entity.privacy.present?

      privacy_key = entity.privacy.to_s.downcase

      # Map privacy values to Bootstrap text-bg-* styles. Consumers can override by passing `style:`.
      privacy_style_map = {
        'public' => 'success',
        'private' => 'secondary',
        'community' => 'info'
      }

      chosen_style = style || privacy_style_map[privacy_key] || 'primary'
      privacy_label = privacy_display_value(entity)
      tooltip_text = t('better_together.shared.privacy_tooltip', privacy: privacy_label)

      badge = create_badge(
        privacy_label,
        rounded: rounded,
        style: chosen_style,
        tooltip: tooltip_text,
        aria_label: t('better_together.shared.privacy_level', privacy: privacy_label)
      )
      safe_join([badge, effective_privacy_badge(entity, rounded:)].compact, ' ')
    end

    # Shown beside the privacy badge only while a private platform or community
    # is holding a more open record back, so the list tells the real audience.
    def effective_privacy_badge(entity, rounded: true)
      return unless entity.respond_to?(:privacy_capped?) && entity.privacy_capped?

      label = t("attributes.privacy_list.#{entity.effective_privacy}", default: entity.effective_privacy.humanize)
      text = t('better_together.shared.effective_privacy', privacy: label)
      tooltip = t('better_together.shared.effective_privacy_tooltip', privacy: label)
      content_tag(:span, create_badge(text, rounded:, style: 'warning', tooltip:),
                  id: dom_id(entity, :effective_privacy_badge), data: { effective_privacy: entity.effective_privacy })
    end

    # Return the mapped bootstrap-style for an entity's privacy. Useful for wiring
    # styling elsewhere (for example: tinting checkboxes to match privacy badge).
    def privacy_style(entity)
      return nil unless entity.respond_to?(:privacy) && entity.privacy.present?

      privacy_key = entity.privacy.to_s.downcase
      privacy_style_map = {
        'public' => 'success',
        'private' => 'secondary',
        'community' => 'info'
      }

      privacy_style_map[privacy_key] || 'primary'
    end

    # EVENT_STATUS BADGE TO SHOW DRAFT OR CANCELED STATUS
    # rubocop:disable-next Metrics/MethodLength
    def event_status_badge(event, rounded: true, style: nil) # rubocop:disable Metrics/MethodLength
      return unless event.respond_to?(:status) && event.status.present?

      event_status_key = event.status.to_s.downcase
      # Map event status values to Bootstrap text-bg-* styles. Consumers can override by passing `style:`.
      event_status_style_map = {
        'draft' => 'warning',
        'cancelled' => 'danger',
        'not_held' => 'secondary'
      }

      chosen_style = style || event_status_style_map[event_status_key] || 'primary'
      event_status_label = t("better_together.events.statuses.#{event_status_key}")
      tooltip_text = t('better_together.shared.event_status_tooltip', status: event_status_label)

      create_badge(
        event_status_label,
        rounded: rounded,
        style: chosen_style,
        tooltip: tooltip_text,
        aria_label: t('better_together.shared.event_status_level', status: event_status_label),
        extra_class: 'event-status-badge'
      )
    end

    # Render a "Repeats" badge for a recurring entity (e.g. Event). Visible
    # text label, never color-only — the tooltip/aria-label carries the full
    # human-readable recurrence summary (via RecurrenceHelper#format_recurrence_rule)
    # so the badge and any displayed next-occurrence date can never contradict
    # each other silently.
    def recurring_badge(entity, rounded: true, style: 'info')
      return unless entity.respond_to?(:recurring?) && entity.recurring?

      summary = format_recurrence_rule(entity.recurrence)

      create_badge(
        t('better_together.shared.recurring_badge_label'),
        rounded: rounded,
        style: style,
        tooltip: summary,
        aria_label: t('better_together.shared.recurring_badge_aria_label', summary: summary),
        extra_class: 'event-recurring-badge'
      )
    end

    private

    # rubocop:disable-next Metrics/ParameterLists
    def create_badge(label, rounded: true, style: 'primary', tooltip: nil, aria_label: nil, extra_class: nil)
      rounded_class = rounded ? 'rounded-pill' : ''
      style_class = "text-bg-#{style}"

      options = { class: "badge #{rounded_class} #{style_class} icon-above-stretched-link #{extra_class}".strip }
      options['data-bs-toggle'] = 'tooltip' if tooltip
      options[:title] = tooltip if tooltip
      options['aria-label'] = aria_label if aria_label

      content_tag :span, label, options
    end
  end
end
