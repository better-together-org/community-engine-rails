# frozen_string_literal: true

module BetterTogether
  # Helper module for building sitemaps that include Better Together engine resources
  # Host apps can include this module in their config/sitemap.rb to easily add
  # core platform resources to their sitemap.
  #
  # @example Basic usage in host app's config/sitemap.rb
  #   SitemapGenerator::Sitemap.default_host = "https://example.com"
  #
  #   SitemapGenerator::Sitemap.create do
  #     # Add all Better Together core resources
  #     BetterTogether::SitemapHelper.add_better_together_resources(self)
  #
  #     # Add host app specific resources
  #     MyModel.find_each do |record|
  #       add my_model_path(record), lastmod: record.updated_at
  #     end
  #   end
  #
  # @example Selective inclusion
  #   SitemapGenerator::Sitemap.create do
  #     BetterTogether::SitemapHelper.add_pages(self)
  #     BetterTogether::SitemapHelper.add_posts(self)
  #     # Skip communities, conversations, events if not needed
  #   end
  module SitemapHelper
    class << self
      # Add all Better Together core resources to the sitemap for a specific locale
      # @param sitemap [SitemapGenerator::Builder::SitemapFile] The sitemap builder instance
      # @param locale [Symbol, String] The locale to generate URLs for
      # @param platform [BetterTogether::Platform] restricts indexed content to this
      #   platform's own communities/posts/events/pages. Defaults to the host platform
      #   so callers that don't pass one keep the historical single-tenant behavior
      #   rather than silently indexing every platform's content together.
      def add_better_together_resources(sitemap, locale = I18n.default_locale, platform: default_platform)
        add_home_page(sitemap, locale)
        add_communities(sitemap, locale, platform:)
        add_posts(sitemap, locale, platform:)
        add_events(sitemap, locale, platform:)
        add_pages(sitemap, locale, platform:)
        add_publications(sitemap, locale, platform:)
      end

      # Add the home page to the sitemap
      # @param sitemap [SitemapGenerator::Builder::SitemapFile] The sitemap builder instance
      # @param locale [Symbol, String] The locale to generate URLs for
      def add_home_page(sitemap, locale = I18n.default_locale)
        # lastmod: false - static route, and sitemap_generator would otherwise
        # stamp Time.now, making every regeneration a different file.
        sitemap.add helpers.home_page_path(locale: locale), lastmod: false
      end

      # Add communities index and individual public community pages
      # @param sitemap [SitemapGenerator::Builder::SitemapFile] The sitemap builder instance
      # @param locale [Symbol, String] The locale to generate URLs for
      # @param platform [BetterTogether::Platform] restricts to this platform's own communities
      def add_communities(sitemap, locale = I18n.default_locale, platform: default_platform)
        sitemap.add helpers.communities_path(locale: locale), lastmod: false
        BetterTogether::Community.sitemap_listable(platform).find_each do |community|
          sitemap.add helpers.community_path(community, locale: locale),
                      lastmod: community.updated_at
        end
      end

      # Add posts index and individual published public post pages
      # @param sitemap [SitemapGenerator::Builder::SitemapFile] The sitemap builder instance
      # @param locale [Symbol, String] The locale to generate URLs for
      # @param platform [BetterTogether::Platform] restricts to this platform's own posts
      def add_posts(sitemap, locale = I18n.default_locale, platform: default_platform)
        sitemap.add helpers.posts_path(locale: locale), lastmod: false
        BetterTogether::Post.for_platform(platform).published.privacy_public.within_privacy_ceiling.find_each do |post|
          sitemap.add helpers.post_path(post, locale: locale),
                      lastmod: post.updated_at
        end
      end

      # Add the publications index and every public publication and issue
      # @param sitemap [SitemapGenerator::Builder::SitemapFile] The sitemap builder instance
      # @param locale [Symbol, String] The locale to generate URLs for
      # @param platform [BetterTogether::Platform] restricts to this platform's own publications
      def add_publications(sitemap, locale = I18n.default_locale, platform: default_platform)
        publications = public_records(BetterTogether::Publication, platform)
        return if publications.none?

        sitemap.add helpers.publications_path(locale: locale), lastmod: false
        publications.find_each do |publication|
          sitemap.add helpers.publication_path(publication.identifier, locale: locale), lastmod: publication.updated_at
        end
        add_publication_issues(sitemap, locale, publications, platform)
      end

      def add_publication_issues(sitemap, locale, publications, platform)
        volumes = BetterTogether::PublicationVolume.where(publication_id: publications.select(:id))
        public_records(BetterTogether::PublicationIssue, platform)
          .where(publication_volume_id: volumes.select(:id))
          .includes(volume: :publication).find_each do |issue|
            path = helpers.publication_issue_path(issue.publication.identifier, issue.volume.number, issue.number,
                                                  locale: locale)
            sitemap.add path, lastmod: issue.updated_at
          end
      end

      def public_records(model, platform)
        model.where(platform_id: platform.id).published.privacy_public.within_privacy_ceiling
      end

      # Add events index and individual public event pages
      # @param sitemap [SitemapGenerator::Builder::SitemapFile] The sitemap builder instance
      # @param locale [Symbol, String] The locale to generate URLs for
      # @param platform [BetterTogether::Platform] restricts to this platform's own events
      def add_events(sitemap, locale = I18n.default_locale, platform: default_platform)
        sitemap.add helpers.events_path(locale: locale), lastmod: false
        BetterTogether::Event.for_platform(platform).privacy_public.within_privacy_ceiling.find_each do |event|
          sitemap.add helpers.event_path(event, locale: locale),
                      lastmod: event.updated_at
        end
      end

      # Add public published pages
      # @param sitemap [SitemapGenerator::Builder::SitemapFile] The sitemap builder instance
      # @param locale [Symbol, String] The locale to generate URLs for
      # @param platform [BetterTogether::Platform] restricts to this platform's own pages
      def add_pages(sitemap, locale = I18n.default_locale, platform: default_platform)
        BetterTogether::Page.for_platform(platform).published.privacy_public.within_privacy_ceiling.find_each do |page|
          sitemap.add helpers.render_page_path(path: page.slug, locale: locale),
                      lastmod: page.updated_at
        end
      end

      private

      # @return [Module] URL helpers from the Better Together engine
      def helpers
        @helpers ||= BetterTogether::Engine.routes.url_helpers
      end

      # @return [BetterTogether::Platform, nil] the host platform, used when no
      #   explicit platform is passed - matches sitemap.rake and SitemapsController,
      #   which currently only generate and serve a single, host-attributed sitemap.
      def default_platform
        BetterTogether::Platform.find_by(host: true)
      end
    end
  end
end
