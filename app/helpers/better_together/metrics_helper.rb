# frozen_string_literal: true

module BetterTogether
  module MetricsHelper # rubocop:todo Style/Documentation
    def metrics_body_tag(body_class: '', &) # rubocop:todo Metrics/MethodLength
      options = {
        class: body_class,
        data: {
          controller: 'better_together--metrics',
          # A page reached by a private link records no clicks: its address is the key.
          link_metrics_url: (metrics_link_clicks_path(locale: I18n.locale) unless @private_link_page),
          page_view_url: metrics_page_views_path(locale: I18n.locale),
          viewable_type: metric_viewable_type,
          viewable_id: metric_viewable_id
        }
      }
      content_tag(:body, options, &)
    end
  end
end
