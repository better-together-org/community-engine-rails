# frozen_string_literal: true

module BetterTogether
  # Breadcrumb trail for pages, plus the JSON-LD to render it. A nested slug (about/mission) follows the
  # pages above it; otherwise the navigation hierarchy is used, and failing that the trail is Home > page.
  module BreadcrumbsHelper
    Crumb = Struct.new(:title, :url, keyword_init: true)

    # Trail from home to the page, memoized per request. Empty for the home page.
    def breadcrumb_trail_for(page)
      @breadcrumb_trails ||= {}
      @breadcrumb_trails[page.id] ||= build_breadcrumb_trail(page)
    end

    # Stable key part so cached page markup follows navigation and title changes.
    def breadcrumb_trail_cache_key(page)
      Digest::SHA256.hexdigest(breadcrumb_trail_for(page).map { |crumb| [crumb.title, crumb.url] }.to_json)
    end

    # Schema.org BreadcrumbList for the trail. Entries without a URL are skipped.
    def breadcrumb_list_json_ld(trail, current_url:)
      items = trail.map { |crumb| [crumb.title, crumb.url] }
      items.last[1] ||= current_url if items.any?
      elements = items.select { |(_title, url)| url.present? }.each_with_index.map do |(title, url), index|
        { '@type' => 'ListItem', 'position' => index + 1, 'name' => title, 'item' => absolute_breadcrumb_url(url) }
      end

      { '@context' => 'https://schema.org', '@type' => 'BreadcrumbList', 'itemListElement' => elements }
    end

    private

    def build_breadcrumb_trail(page)
      return [] if breadcrumb_home_page?(page)

      home = Crumb.new(title: t('breadcrumbs.home'), url: base_path_with_locale)
      [home, *breadcrumb_ancestors_for(page), Crumb.new(title: page.title, url: nil)]
    end

    def breadcrumb_home_page?(page)
      page.identifier == 'home' || page.slug == 'home'
    end

    def breadcrumb_ancestors_for(page)
      parent = breadcrumb_parent_page(page)
      return breadcrumb_ancestors_for(parent) + [Crumb.new(title: parent.title, url: URI.parse(parent.url).path)] if parent

      # A menu heading named after the page would only repeat it.
      (navigation_breadcrumbs_for(page) || []).reject { |crumb| crumb.title == page.title }
    end

    # The nearest page above this one in its slug that the viewer may see.
    def breadcrumb_parent_page(page)
      slugs = breadcrumb_parent_slugs(page.slug.to_s)
      return if slugs.empty?

      found = breadcrumb_slug_translations(slugs).index_by(&:value)
      slugs.filter_map { |slug| found[slug]&.translatable }.first
    end

    # "a/b/c" gives "a/b" then "a".
    def breadcrumb_parent_slugs(slug)
      segments = slug.split('/')[0...-1]
      segments.each_index.map { |index| segments[0..index].join('/') }.reverse
    end

    def breadcrumb_slug_translations(slugs)
      Mobility::Backends::ActiveRecord::KeyValue::StringTranslation.where(
        translatable_type: 'BetterTogether::Page', key: 'slug', value: slugs,
        translatable_id: policy_scope(::BetterTogether::Page).select(:id)
      ).includes(:translatable).to_a
    end

    # Ancestors of the page's navigation item (header area first), or nil when
    # the page is not in a navigation tree.
    def navigation_breadcrumbs_for(page)
      item = breadcrumb_navigation_item(page)
      return unless item && navigation_item_visible_for?(item)

      navigation_ancestors(item).map { |ancestor| navigation_crumb(ancestor) }
    end

    # A header item may link the page by record or by address; either beats a footer listing.
    def breadcrumb_navigation_item(page)
      items = ::BetterTogether::NavigationItem.where(linkable: page).includes(:navigation_area).to_a
      header = platform_header_nav_area
      return items.first unless header

      items.find { |item| item.navigation_area_id == header.id } ||
        header.navigation_items.find_by(url: URI.parse(page.url).path) ||
        items.first
    end

    def navigation_ancestors(item)
      ancestors = []
      while (item = item.parent)
        ancestors.unshift(item)
      end
      ancestors
    end

    # Dropdown headings have no page of their own; they borrow the link of a child with the same name.
    def navigation_crumb(item)
      url = item.url.to_s
      url = item.children.find { |child| child.title == item.title }&.url.to_s if url.start_with?('#')
      Crumb.new(title: item.title, url: url.start_with?('#') || url.blank? ? nil : url)
    end

    def absolute_breadcrumb_url(url)
      url.to_s.start_with?('http://', 'https://') ? url : "#{base_url}#{url}"
    end
  end
end
